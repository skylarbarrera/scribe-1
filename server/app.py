"""HTTP server with routing and multipart parsing."""

from __future__ import annotations

import contextlib
import json
import signal
import tempfile
import threading
import time as _time
from datetime import UTC, datetime
from email.parser import BytesParser
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from socketserver import ThreadingMixIn

_HOST = "127.0.0.1"
_PORT = 7331
START_TIME = _time.time()


def log(msg: str) -> None:
    """Print a timestamped log message."""
    ts = datetime.now(tz=UTC).strftime("%Y-%m-%d %H:%M:%S")
    print(f"[{ts}] {msg}", flush=True)  # noqa: T201


def _parse_multipart_body(
    content_type: str,
    body: bytes,
) -> tuple[Path | None, dict]:
    """Parse multipart/form-data body into (audio_temp_path, metadata_dict).

    Uses email.parser (stdlib, not deprecated) instead of cgi.FieldStorage.
    """
    # Build a fake MIME message so the email parser can split parts.
    header_bytes = f"Content-Type: {content_type}\r\n\r\n".encode()
    msg = BytesParser().parsebytes(header_bytes + body)

    audio_path: Path | None = None
    metadata: dict = {}

    if not msg.is_multipart():
        return None, {}

    for part in msg.walk():
        disposition = part.get("Content-Disposition", "")
        if 'name="audio"' in disposition:
            payload = part.get_payload(decode=True)
            if isinstance(payload, bytes):
                # Determine file extension from filename if present.
                suffix = ".wav"
                if "filename=" in disposition:
                    fname = disposition.split("filename=")[-1].strip('" ')
                    ext = Path(fname).suffix
                    if ext:
                        suffix = ext
                fd = tempfile.NamedTemporaryFile(suffix=suffix, delete=False)  # noqa: SIM115
                fd.write(payload)
                fd.close()
                audio_path = Path(fd.name)
        elif 'name="metadata"' in disposition:
            payload = part.get_payload(decode=True)
            if isinstance(payload, bytes):
                with contextlib.suppress(json.JSONDecodeError):
                    metadata = json.loads(payload.decode())

    return audio_path, metadata


class ScribeHandler(BaseHTTPRequestHandler):
    """Routes requests to handler functions."""

    def _cors_headers(self) -> None:
        """Add CORS headers for the Tauri dev webview."""
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, DELETE, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")

    def do_OPTIONS(self) -> None:
        """Handle CORS preflight requests."""
        self.send_response(204)
        self._cors_headers()
        self.end_headers()

    def send_json(self, status: int, data: dict) -> None:
        """Send a JSON response."""
        try:
            body = json.dumps(data).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self._cors_headers()
            self.end_headers()
            self.wfile.write(body)
        except BrokenPipeError:
            pass

    def read_json_body(self) -> dict:
        """Read and parse a JSON request body."""
        length = int(self.headers.get("Content-Length", 0))
        if length == 0:
            return {}
        raw = self.rfile.read(length)
        try:
            return json.loads(raw)
        except json.JSONDecodeError:
            return {}

    def read_multipart(self) -> tuple[Path | None, dict]:
        """Parse multipart/form-data. Return (audio_path, metadata_dict).

        The audio file is written to a temp file that the caller must clean up.
        """
        content_type = self.headers.get("Content-Type", "")
        if "multipart/form-data" not in content_type:
            return None, {}

        length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(length)
        return _parse_multipart_body(content_type, body)

    # --- Routing ---

    def do_GET(self) -> None:
        """Route GET requests."""
        from urllib.parse import urlparse  # noqa: PLC0415

        from server.handlers import (  # noqa: PLC0415
            handle_calendar_auth_url,
            handle_calendar_callback,
            handle_calendar_profile,
            handle_calendar_status,
            handle_health,
            handle_list_speakers,
            handle_record_status,
        )

        path = urlparse(self.path).path

        if path == "/health":
            handle_health(self)
        elif path == "/speakers":
            handle_list_speakers(self)
        elif path == "/record/status":
            handle_record_status(self)
        elif path == "/calendar/auth-url":
            handle_calendar_auth_url(self)
        elif path == "/calendar/status":
            handle_calendar_status(self)
        elif path == "/calendar/profile":
            handle_calendar_profile(self)
        elif path == "/oauth/callback":
            handle_calendar_callback(self)
        else:
            self.send_json(404, {"error": "not found"})

    def do_POST(self) -> None:
        """Route POST requests."""
        from server.handlers import (  # noqa: PLC0415
            handle_calendar_disconnect,
            handle_compute_embedding,
            handle_enroll_embedding,
            handle_enroll_speaker,
            handle_record_start,
            handle_record_stop,
            handle_summarize,
            handle_transcribe,
            handle_transcribe_diarize,
        )

        if self.path == "/transcribe":
            handle_transcribe(self)
        elif self.path == "/transcribe-diarize":
            handle_transcribe_diarize(self)
        elif self.path == "/compute-embedding":
            handle_compute_embedding(self)
        elif self.path == "/speakers":
            handle_enroll_speaker(self)
        elif self.path == "/speakers/enroll-embedding":
            handle_enroll_embedding(self)
        elif self.path == "/record/start":
            handle_record_start(self)
        elif self.path == "/record/stop":
            handle_record_stop(self)
        elif self.path == "/summarize":
            handle_summarize(self)
        elif self.path == "/calendar/disconnect":
            handle_calendar_disconnect(self)
        else:
            self.send_json(404, {"error": "not found"})

    def do_DELETE(self) -> None:
        """Route DELETE requests."""
        from urllib.parse import unquote  # noqa: PLC0415

        from server.handlers import handle_delete_speaker  # noqa: PLC0415

        if self.path.startswith("/speakers/"):
            name = unquote(self.path[len("/speakers/"):])
            handle_delete_speaker(self, name)
        else:
            self.send_json(404, {"error": "not found"})

    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        """Suppress default stderr logging."""


class _ThreadedHTTPServer(ThreadingMixIn, HTTPServer):
    """Threaded so concurrent requests don't block each other."""

    allow_reuse_address = True
    daemon_threads = True


def serve(host: str = _HOST, port: int = _PORT) -> None:
    """Start the scribe API server."""
    server = _ThreadedHTTPServer((host, port), ScribeHandler)
    log(f"scribe-server listening on {host}:{port}")

    def _shutdown(signum: int, _frame: object) -> None:
        sig_name = signal.Signals(signum).name
        log(f"Received {sig_name}, shutting down...")
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, _shutdown)
    signal.signal(signal.SIGINT, _shutdown)

    try:
        server.serve_forever()
    finally:
        server.server_close()
        log("Server stopped.")
