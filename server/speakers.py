"""Enrolled-speaker persistence (JSON file at ~/.config/scribe/speakers.json)."""

from __future__ import annotations

import json
from pathlib import Path

_SPEAKERS_DIR = Path.home() / ".config" / "scribe"
_SPEAKERS_FILE = _SPEAKERS_DIR / "speakers.json"


def _read_store() -> list[dict]:
    """Read the JSON file, return list of speaker entries."""
    if not _SPEAKERS_FILE.exists():
        return []
    try:
        return json.loads(_SPEAKERS_FILE.read_text())
    except (json.JSONDecodeError, OSError):
        return []


def _write_store(speakers: list[dict]) -> None:
    """Write list of speaker entries to JSON file."""
    _SPEAKERS_DIR.mkdir(parents=True, exist_ok=True)
    _SPEAKERS_FILE.write_text(json.dumps(speakers))


def load_speakers() -> list[dict]:
    """Return all enrolled speakers with embeddings."""
    return _read_store()


def save_speaker(name: str, embedding: list[float], *, email: str | None = None) -> None:
    """Add or update a speaker.

    When *email* is provided it is stored alongside the profile and used as
    the dedup key (two people can share a display name but not an email).
    Falls back to matching by *name* for backwards compatibility.
    """
    speakers = _read_store()
    for entry in speakers:
        # Prefer email match when both sides have one.
        if email and entry.get("email") == email:
            entry["name"] = name
            entry["embedding"] = embedding
            _write_store(speakers)
            return
        if entry["name"] == name and not email:
            entry["embedding"] = embedding
            _write_store(speakers)
            return
    record: dict = {"name": name, "embedding": embedding}
    if email:
        record["email"] = email
    speakers.append(record)
    _write_store(speakers)


def delete_speaker(name: str) -> None:
    """Remove a speaker by name."""
    speakers = _read_store()
    speakers = [s for s in speakers if s["name"] != name]
    _write_store(speakers)


def load_speakers_by_emails(emails: list[str]) -> list[dict]:
    """Return enrolled speakers whose email is in *emails*."""
    email_set = {e.lower() for e in emails}
    return [s for s in _read_store() if s.get("email", "").lower() in email_set]


def list_speaker_names() -> list[str]:
    """Return just the names of enrolled speakers."""
    return [s["name"] for s in _read_store()]
