# Server

Python HTTP server on `127.0.0.1:7331`. Owns all ML inference, mic recording, speaker storage, and Google OAuth.

## File Layout

```
server/
├── __init__.py         # Package init, serve() entry point
├── app.py              # ThreadingHTTPServer, request routing, multipart parsing
├── handlers.py         # All endpoint handlers
├── recorder.py         # Mic recording via sounddevice subprocess
├── speakers.py         # Speaker enrollment storage
├── calendar.py         # Google OAuth flow + token persistence
├── embeddings.py       # Senko diarizer init + cosine speaker matching
└── types.py            # Shared type definitions

scribe.py               # Core ML pipeline (top-level, not in server/)
```

## ML Pipeline

Defined in `scribe.py`. Four stages:

1. **Audio prep** (`prepare_audio`): ffmpeg converts input to 16kHz mono WAV via temp file context manager.

2. **Diarization** (`run_diarization`): senko CoreML model on Apple Silicon. Returns speaker-labeled time segments + 192-dim centroid embeddings per speaker.

3. **Transcription** (`run_transcription`): parakeet-mlx on Apple Silicon (MLX framework). Returns timestamped text segments.

4. **Merge** (`merge`): Aligns diarization speaker labels with transcription text. Each output segment has speaker + text + start/end timestamps.

Speaker matching happens in `server/embeddings.py`: cosine similarity between meeting centroids and enrolled speaker embeddings. Threshold-based matching assigns real names; unmatched speakers keep `SPEAKER_XX` labels.

## Recording

`server/recorder.py` — Recording runs in a **detached child process** (not a thread) to avoid deadlocks with Python 3.13's multi-threaded runtime.

```
start_recording()
  → spawns subprocess via Popen (start_new_session=True)
  → child writes PID to $TMPDIR/scribe-server/recorder.pid
  → child records via sounddevice into numpy buffer
  → on SIGTERM: writes WAV via soundfile, writes metadata JSON, exits

stop_recording()
  → reads PID from file
  → sends SIGTERM
  → waits for metadata JSON to appear
  → returns {wav_path, duration_sec}
```

WAV format: 16kHz, mono, 16-bit PCM. Files stored in `$TMPDIR/scribe-server/recordings/`.

## Speaker Storage

`server/speakers.py` — JSON file at `~/.config/scribe/speakers.json`.

Each entry: `{name, embedding: [192 floats], email?}`.

- `save_speaker(name, embedding, email?)` — Dedupes by email first, then name.
- `load_speakers()` — Returns all entries with embeddings.
- `list_speaker_names()` — Returns just names (for the GET /speakers endpoint).
- `delete_speaker(name)` — Removes by name.

## Google OAuth

`server/calendar.py` — Uses `google-auth-oauthlib` for OAuth 2.0 flow.

Scopes: `calendar.events.readonly`, `userinfo.email`, `userinfo.profile`, `openid`.

Tokens stored at `~/.config/scribe/calendar_tokens.json` with profile data (name, email, picture URL).

Auto-refresh: `get_credentials()` refreshes expired tokens automatically. If refresh fails, treats as disconnected (deletes token file).

Profile re-fetch: `get_profile()` checks if name/picture are missing and re-fetches from Google userinfo API if credentials are still valid.

## Storage Locations

| What | Where |
|------|-------|
| OAuth tokens + profile | `~/.config/scribe/calendar_tokens.json` |
| Enrolled speakers | `~/.config/scribe/speakers.json` |
| OAuth client credentials | `server/client_credentials.json` (gitignored) |
| Recording WAVs | `$TMPDIR/scribe-server/recordings/` |
| Recording PID file | `$TMPDIR/scribe-server/recorder.pid` |
| Recording metadata | `$TMPDIR/scribe-server/recorder.json` |

## Known Gotchas

- **Transcription is synchronous**: `/transcribe-diarize` blocks until ML inference completes. 10-30s+ for typical meetings. The Swift client uses a 5-minute timeout.
- **Single-threaded ML**: `ThreadingMixIn` handles concurrent HTTP requests, but ML models aren't thread-safe. Don't queue multiple transcriptions simultaneously.
- **OAuth scope migration**: Old tokens may lack `userinfo.profile`. Users need to disconnect and reconnect to get name/picture. The server works around this by re-fetching profile data on each `/calendar/profile` call.
- **Subprocess recording**: Uses `Popen` with `start_new_session=True` instead of `os.fork()` to avoid Python 3.13 deadlocks. Communicates via PID file + SIGTERM + metadata JSON file.
- **ffmpeg required**: Audio prep shells out to ffmpeg for format conversion. Must be on PATH.
