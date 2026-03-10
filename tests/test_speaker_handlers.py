"""Tests for speaker-related handlers in server.handlers."""

from unittest.mock import MagicMock, patch


def _make_handler():
    """Create a mock ScribeHandler with the required interface."""
    handler = MagicMock()
    handler.send_json = MagicMock()
    handler.read_multipart = MagicMock()
    return handler


class TestHandleListSpeakers:
    def test_returns_speaker_names(self):
        from server.handlers import handle_list_speakers

        handler = _make_handler()
        with patch("server.speakers.list_speaker_names", return_value=["Alice", "Bob"]):
            handle_list_speakers(handler)

        handler.send_json.assert_called_once_with(
            200,
            {"speakers": [{"name": "Alice"}, {"name": "Bob"}]},
        )

    def test_returns_empty_list(self):
        from server.handlers import handle_list_speakers

        handler = _make_handler()
        with patch("server.speakers.list_speaker_names", return_value=[]):
            handle_list_speakers(handler)

        handler.send_json.assert_called_once_with(200, {"speakers": []})


class TestHandleEnrollSpeaker:
    def test_enrolls_speaker_successfully(self, tmp_path):
        from server.handlers import handle_enroll_speaker

        audio_file = tmp_path / "sample.wav"
        audio_file.write_bytes(b"fake audio")

        handler = _make_handler()
        handler.read_multipart.return_value = (audio_file, {"name": "Alice"})

        with (
            patch("server.handlers.compute_embedding", return_value=[0.1, 0.2, 0.3]),
            patch("server.speakers.save_speaker") as mock_save,
        ):
            handle_enroll_speaker(handler)

        mock_save.assert_called_once_with("Alice", [0.1, 0.2, 0.3])
        handler.send_json.assert_called_once_with(200, {"name": "Alice", "status": "enrolled"})
        assert not audio_file.exists()

    def test_rejects_missing_audio(self):
        from server.handlers import handle_enroll_speaker

        handler = _make_handler()
        handler.read_multipart.return_value = (None, {})

        handle_enroll_speaker(handler)

        handler.send_json.assert_called_once()
        status, body = handler.send_json.call_args[0]
        assert status == 400
        assert "audio" in body["error"].lower()

    def test_rejects_missing_name(self, tmp_path):
        from server.handlers import handle_enroll_speaker

        audio_file = tmp_path / "sample.wav"
        audio_file.write_bytes(b"fake audio")

        handler = _make_handler()
        handler.read_multipart.return_value = (audio_file, {})

        handle_enroll_speaker(handler)

        handler.send_json.assert_called_once()
        status, body = handler.send_json.call_args[0]
        assert status == 400
        assert "name" in body["error"].lower()
        assert not audio_file.exists()

    def test_rejects_blank_name(self, tmp_path):
        from server.handlers import handle_enroll_speaker

        audio_file = tmp_path / "sample.wav"
        audio_file.write_bytes(b"fake audio")

        handler = _make_handler()
        handler.read_multipart.return_value = (audio_file, {"name": "   "})

        handle_enroll_speaker(handler)

        status, body = handler.send_json.call_args[0]
        assert status == 400

    def test_handles_embedding_error(self, tmp_path):
        from scribe import ScribeError
        from server.handlers import handle_enroll_speaker

        audio_file = tmp_path / "sample.wav"
        audio_file.write_bytes(b"fake audio")

        handler = _make_handler()
        handler.read_multipart.return_value = (audio_file, {"name": "Alice"})

        with patch(
            "server.handlers.compute_embedding",
            side_effect=ScribeError("No speech detected"),
        ):
            handle_enroll_speaker(handler)

        status, body = handler.send_json.call_args[0]
        assert status == 500
        assert "No speech detected" in body["error"]
        assert not audio_file.exists()


class TestHandleDeleteSpeaker:
    def test_deletes_speaker(self):
        from server.handlers import handle_delete_speaker

        handler = _make_handler()

        with patch("server.speakers.delete_speaker") as mock_del:
            handle_delete_speaker(handler, "Alice")

        mock_del.assert_called_once_with("Alice")
        handler.send_json.assert_called_once_with(200, {"status": "deleted"})
