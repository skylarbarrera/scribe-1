"""Tests for server.speakers — enrolled-speaker JSON persistence."""

import json
from pathlib import Path

import pytest


@pytest.fixture()
def speakers_file(tmp_path, monkeypatch):
    """Redirect speakers storage to a temp directory."""
    speakers_dir = tmp_path / ".config" / "scribe"
    speakers_json = speakers_dir / "speakers.json"

    import server.speakers as mod

    monkeypatch.setattr(mod, "_SPEAKERS_DIR", speakers_dir)
    monkeypatch.setattr(mod, "_SPEAKERS_FILE", speakers_json)
    return speakers_json


class TestLoadSpeakers:
    def test_returns_empty_when_no_file(self, speakers_file):
        from server.speakers import load_speakers

        assert load_speakers() == []

    def test_returns_stored_speakers(self, speakers_file):
        from server.speakers import load_speakers

        data = [{"name": "Alice", "embedding": [0.1, 0.2]}]
        speakers_file.parent.mkdir(parents=True, exist_ok=True)
        speakers_file.write_text(json.dumps(data))
        assert load_speakers() == data

    def test_returns_empty_on_corrupt_json(self, speakers_file):
        from server.speakers import load_speakers

        speakers_file.parent.mkdir(parents=True, exist_ok=True)
        speakers_file.write_text("{bad json")
        assert load_speakers() == []


class TestSaveSpeaker:
    def test_adds_new_speaker(self, speakers_file):
        from server.speakers import load_speakers, save_speaker

        save_speaker("Bob", [0.3, 0.4])
        result = load_speakers()
        assert len(result) == 1
        assert result[0]["name"] == "Bob"
        assert result[0]["embedding"] == [0.3, 0.4]

    def test_updates_existing_speaker(self, speakers_file):
        from server.speakers import load_speakers, save_speaker

        save_speaker("Bob", [0.3, 0.4])
        save_speaker("Bob", [0.5, 0.6])
        result = load_speakers()
        assert len(result) == 1
        assert result[0]["embedding"] == [0.5, 0.6]

    def test_adds_multiple_speakers(self, speakers_file):
        from server.speakers import load_speakers, save_speaker

        save_speaker("Alice", [0.1, 0.2])
        save_speaker("Bob", [0.3, 0.4])
        result = load_speakers()
        assert len(result) == 2

    def test_creates_directory_if_missing(self, speakers_file):
        from server.speakers import save_speaker

        assert not speakers_file.parent.exists()
        save_speaker("Alice", [0.1])
        assert speakers_file.exists()


class TestDeleteSpeaker:
    def test_removes_speaker(self, speakers_file):
        from server.speakers import delete_speaker, load_speakers, save_speaker

        save_speaker("Alice", [0.1])
        save_speaker("Bob", [0.2])
        delete_speaker("Alice")
        result = load_speakers()
        assert len(result) == 1
        assert result[0]["name"] == "Bob"

    def test_noop_for_nonexistent_speaker(self, speakers_file):
        from server.speakers import delete_speaker, load_speakers, save_speaker

        save_speaker("Alice", [0.1])
        delete_speaker("Ghost")
        assert len(load_speakers()) == 1


class TestListSpeakerNames:
    def test_returns_names_only(self, speakers_file):
        from server.speakers import list_speaker_names, save_speaker

        save_speaker("Alice", [0.1])
        save_speaker("Bob", [0.2])
        names = list_speaker_names()
        assert names == ["Alice", "Bob"]

    def test_returns_empty_when_no_speakers(self, speakers_file):
        from server.speakers import list_speaker_names

        assert list_speaker_names() == []
