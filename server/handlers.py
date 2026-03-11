"""Endpoint handlers for the scribe API server."""

from __future__ import annotations

import time as _time
from typing import TYPE_CHECKING

from scribe import (
    ScribeError,
    _create_diarizer,
    merge,
    prepare_audio,
    run_diarization,
    run_transcription,
)
from server.app import START_TIME
from server.embeddings import compute_embedding, match_speakers

if TYPE_CHECKING:
    import numpy as np

    from server.app import ScribeHandler


def handle_health(handler: ScribeHandler) -> None:
    """GET /health — service status."""
    from server.recorder import get_status  # noqa: PLC0415
    from server.summarizer import is_summarization_available  # noqa: PLC0415

    recording_info = get_status()
    handler.send_json(200, {
        "status": "ok",
        "recording": recording_info is not None,
        "uptime_sec": int(_time.time() - START_TIME),
        "capabilities": {
            "summarization": is_summarization_available(),
        },
    })


def handle_transcribe(handler: ScribeHandler) -> None:
    """POST /transcribe — audio file to transcript segments (no diarization)."""
    audio_path, _ = handler.read_multipart()
    if audio_path is None:
        handler.send_json(400, {"error": "No audio file. Send as multipart field 'audio'."})
        return

    try:
        with prepare_audio(audio_path) as wav_path:
            segments = run_transcription(wav_path)

        handler.send_json(200, {
            "segments": [
                {"text": s.text, "start": round(s.start, 3), "end": round(s.end, 3)}
                for s in segments
            ],
        })
    except ScribeError as exc:
        handler.send_json(500, {"error": str(exc)})
    finally:
        audio_path.unlink(missing_ok=True)


def handle_transcribe_diarize(handler: ScribeHandler) -> None:
    """POST /transcribe-diarize — audio + optional enrolled embeddings.

    Returns speaker-attributed transcript with centroids for all speakers.
    """
    audio_path, metadata = handler.read_multipart()
    if audio_path is None:
        handler.send_json(400, {"error": "No audio file. Send as multipart field 'audio'."})
        return

    try:
        diarizer = _create_diarizer()

        with prepare_audio(audio_path) as wav_path:
            # Run diarization via senko (returns raw result with centroids).
            diarize_result = diarizer.diarize(str(wav_path))

            if diarize_result is None:
                handler.send_json(200, {
                    "segments": [],
                    "speakers": [],
                    "speaker_centroids": [],
                })
                return

            diar_segments = run_diarization(diarizer, wav_path)

            # Run transcription.
            transcription = run_transcription(wav_path)

        # Merge transcription with diarization.
        merged = merge(diar_segments, transcription)

        # Extract centroids.
        centroids: dict[str, np.ndarray] = diarize_result.get("speaker_centroids", {})

        # Match enrolled speakers if provided.
        enrolled: list[dict[str, object]] = metadata.get("enrolled_speakers", [])
        if not enrolled:
            attendee_emails: list[str] = metadata.get("attendee_emails", [])
            if attendee_emails:
                from server.speakers import load_speakers_by_emails  # noqa: PLC0415

                enrolled = load_speakers_by_emails(attendee_emails)
            else:
                from server.speakers import load_speakers  # noqa: PLC0415

                enrolled = load_speakers()
        label_map = match_speakers(centroids, enrolled)

        # Apply label map to merged segments.
        segments_out = []
        for seg in merged:
            speaker = label_map.get(seg.speaker, seg.speaker)
            segments_out.append({
                "speaker": speaker,
                "text": seg.text,
                "start": round(seg.start, 3),
                "end": round(seg.end, 3),
            })

        # Build speaker list with renamed labels.
        all_speakers = sorted({s["speaker"] for s in segments_out})

        # Build centroid list for frontend storage.
        centroid_list = []
        for label, centroid in centroids.items():
            display_name = label_map.get(label, label)
            centroid_list.append({
                "speaker": display_name,
                "embedding": centroid.tolist(),
            })

        handler.send_json(200, {
            "segments": segments_out,
            "speakers": all_speakers,
            "speaker_centroids": centroid_list,
        })
    except ScribeError as exc:
        handler.send_json(500, {"error": str(exc)})
    finally:
        audio_path.unlink(missing_ok=True)


def handle_compute_embedding(handler: ScribeHandler) -> None:
    """POST /compute-embedding — short audio clip to 192-dim embedding."""
    audio_path, _ = handler.read_multipart()
    if audio_path is None:
        handler.send_json(400, {"error": "No audio file. Send as multipart field 'audio'."})
        return

    try:
        embedding = compute_embedding(audio_path)
        handler.send_json(200, {
            "embedding": embedding,
            "dimension": len(embedding),
        })
    except ScribeError as exc:
        handler.send_json(500, {"error": str(exc)})
    finally:
        audio_path.unlink(missing_ok=True)


def handle_record_start(handler: ScribeHandler) -> None:
    """POST /record/start — start mic recording."""
    from server.recorder import start_recording  # noqa: PLC0415

    body = handler.read_json_body()
    title = body.get("title", "Untitled Recording")

    try:
        start_recording(title=title)
        handler.send_json(200, {"status": "recording", "title": title})
    except RuntimeError as exc:
        handler.send_json(409, {"error": str(exc)})


def handle_record_stop(handler: ScribeHandler) -> None:
    """POST /record/stop — stop recording, return audio path + duration."""
    from server.recorder import stop_recording  # noqa: PLC0415

    try:
        meta = stop_recording()
    except RuntimeError as exc:
        handler.send_json(409, {"error": str(exc)})
        return

    # Lookup calendar events for the recording window.
    event_info = None
    ran_over_into = None
    try:
        from server.calendar import find_events  # noqa: PLC0415

        events = find_events(meta["started_at"], meta["stopped_at"])
        if events:
            event_info = {"title": events[0]["title"], "attendees": events[0]["attendees"]}
        if len(events) > 1:
            ran_over_into = events[1]["title"]
    except Exception:  # noqa: BLE001
        pass  # No calendar or lookup failed — proceed without.

    handler.send_json(200, {
        "status": "stopped",
        "wav_path": meta["wav_path"],
        "duration_sec": meta["duration_sec"],
        "calendar_event": event_info,
        "ran_over_into": ran_over_into,
    })


def handle_record_status(handler: ScribeHandler) -> None:
    """GET /record/status — current recording state."""
    from server.recorder import get_status  # noqa: PLC0415

    info = get_status()
    if info is None:
        handler.send_json(200, {"recording": False})
    else:
        handler.send_json(200, {
            "recording": True,
            "title": info.get("title", ""),
            "elapsed_sec": info.get("elapsed_sec", 0),
        })


def handle_list_speakers(handler: ScribeHandler) -> None:
    """GET /speakers — list enrolled speaker names."""
    from server.speakers import list_speaker_names  # noqa: PLC0415

    names = list_speaker_names()
    handler.send_json(200, {"speakers": [{"name": n} for n in names]})


def handle_enroll_speaker(handler: ScribeHandler) -> None:
    """POST /speakers — enroll a new speaker from an audio sample."""
    from server.speakers import save_speaker  # noqa: PLC0415

    audio_path, metadata = handler.read_multipart()
    if audio_path is None:
        handler.send_json(400, {"error": "No audio file. Send as multipart field 'audio'."})
        return

    name = metadata.get("name", "").strip()
    if not name:
        audio_path.unlink(missing_ok=True)
        handler.send_json(400, {"error": "Missing 'name' in metadata."})
        return

    try:
        embedding = compute_embedding(audio_path)
        save_speaker(name, embedding)
        handler.send_json(200, {"name": name, "status": "enrolled"})
    except ScribeError as exc:
        handler.send_json(500, {"error": str(exc)})
    finally:
        audio_path.unlink(missing_ok=True)


def handle_enroll_embedding(handler: ScribeHandler) -> None:
    """POST /speakers/enroll-embedding — enroll from a pre-computed centroid."""
    from server.speakers import save_speaker  # noqa: PLC0415

    body = handler.read_json_body()
    name = (body.get("name") or "").strip()
    embedding = body.get("embedding")
    email = (body.get("email") or "").strip() or None

    if not name:
        handler.send_json(400, {"error": "Missing 'name' field."})
        return
    if not isinstance(embedding, list) or not embedding:
        handler.send_json(400, {"error": "Missing or invalid 'embedding' field."})
        return

    save_speaker(name, embedding, email=email)
    handler.send_json(200, {"name": name, "status": "enrolled"})


def handle_delete_speaker(handler: ScribeHandler, name: str) -> None:
    """DELETE /speakers/<name> — remove an enrolled speaker."""
    from server.speakers import delete_speaker  # noqa: PLC0415

    delete_speaker(name)
    handler.send_json(200, {"status": "deleted"})


# --- Calendar OAuth handlers ---


def handle_calendar_auth_url(handler: ScribeHandler) -> None:
    """GET /calendar/auth-url — return Google OAuth consent URL."""
    from server.calendar import get_auth_url  # noqa: PLC0415

    try:
        url = get_auth_url()
        handler.send_json(200, {"url": url})
    except Exception as exc:  # noqa: BLE001
        handler.send_json(500, {"error": f"Failed to build auth URL: {exc}"})


def handle_calendar_callback(handler: ScribeHandler) -> None:
    """GET /oauth/callback?code=... — exchange code, return HTML success page.

    This handler returns HTML (not JSON) because the system browser loads it directly.
    """
    from urllib.parse import parse_qs, urlparse  # noqa: PLC0415

    from server.calendar import exchange_code  # noqa: PLC0415

    query = parse_qs(urlparse(handler.path).query)
    code = query.get("code", [None])[0]

    if not code:
        html = b"<html><body><h2>Error</h2><p>No authorization code received.</p></body></html>"
        handler.send_response(400)
        handler.send_header("Content-Type", "text/html")
        handler.send_header("Content-Length", str(len(html)))
        handler.end_headers()
        handler.wfile.write(html)
        return

    try:
        result = exchange_code(code)
        email = result.get("email", "")
        html = (
            "<html><body style='font-family:system-ui;text-align:center;padding:60px'>"
            "<h2>Connected!</h2>"
            f"<p>Signed in as <strong>{email}</strong>.</p>"
            "<p style='color:#666'>You can close this tab and return to Scribe.</p>"
            "</body></html>"
        ).encode()
        handler.send_response(200)
        handler.send_header("Content-Type", "text/html")
        handler.send_header("Content-Length", str(len(html)))
        handler.end_headers()
        handler.wfile.write(html)
    except Exception as exc:  # noqa: BLE001
        html = (
            f"<html><body><h2>Error</h2><p>{exc!s}</p></body></html>"
        ).encode()
        handler.send_response(500)
        handler.send_header("Content-Type", "text/html")
        handler.send_header("Content-Length", str(len(html)))
        handler.end_headers()
        handler.wfile.write(html)


def handle_calendar_profile(handler: ScribeHandler) -> None:
    """GET /calendar/profile — return stored Google profile (name, email, picture)."""
    from server.calendar import get_profile  # noqa: PLC0415

    handler.send_json(200, get_profile())


def handle_calendar_status(handler: ScribeHandler) -> None:
    """GET /calendar/status — fast connection check (file read only)."""
    from server.calendar import get_calendar_status  # noqa: PLC0415

    handler.send_json(200, get_calendar_status())


def handle_calendar_disconnect(handler: ScribeHandler) -> None:
    """POST /calendar/disconnect — revoke tokens and disconnect."""
    from server.calendar import revoke_credentials  # noqa: PLC0415

    revoke_credentials()
    handler.send_json(200, {"status": "disconnected"})


def handle_summarize(handler: ScribeHandler) -> None:
    """POST /summarize — generate meeting summary from transcript segments."""
    from server.summarizer import summarize_meeting  # noqa: PLC0415

    body = handler.read_json_body()
    segments = body.get("segments", [])

    if not segments:
        handler.send_json(400, {"error": "No segments provided."})
        return

    try:
        result = summarize_meeting(segments)
        handler.send_json(200, result)
    except ScribeError as exc:
        handler.send_json(503, {"error": str(exc)})
