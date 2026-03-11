"""Google Calendar OAuth2 flow and Calendar API queries.

Token persistence at ~/.config/scribe/calendar_tokens.json (same dir as speakers.json).
"""

from __future__ import annotations

import json
import threading
from datetime import datetime, timedelta
from pathlib import Path
from typing import TYPE_CHECKING

from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import Flow

if TYPE_CHECKING:
    from googleapiclient.discovery import Resource

_SCOPES = [
    "https://www.googleapis.com/auth/calendar.events.readonly",
    "https://www.googleapis.com/auth/userinfo.email",
    "https://www.googleapis.com/auth/userinfo.profile",
    "openid",
]

_CONFIG_DIR = Path.home() / ".config" / "scribe"
_TOKENS_FILE = _CONFIG_DIR / "calendar_tokens.json"
_CREDENTIALS_FILE = Path(__file__).parent / "client_credentials.json"

_REDIRECT_URI = "http://127.0.0.1:7331/oauth/callback"

# Thread-safety for token refresh (server uses ThreadingMixIn).
_refresh_lock = threading.Lock()

# Persist the Flow instance between get_auth_url() and exchange_code()
# so the PKCE code_verifier survives the redirect round-trip.
_pending_flow: Flow | None = None


def get_auth_url() -> str:
    """Build Google OAuth consent URL."""
    global _pending_flow  # noqa: PLW0603
    _pending_flow = Flow.from_client_secrets_file(
        str(_CREDENTIALS_FILE),
        scopes=_SCOPES,
        redirect_uri=_REDIRECT_URI,
    )
    auth_url, _ = _pending_flow.authorization_url(
        access_type="offline",
        prompt="consent",
    )
    return auth_url


def exchange_code(code: str) -> dict:
    """Exchange authorization code for tokens, fetch user email, persist.

    Returns:
        Dict with "email" (str) on success.

    Raises:
        Exception: On any failure during exchange or email fetch.
    """
    global _pending_flow  # noqa: PLW0603
    if _pending_flow is None:
        msg = "No pending OAuth flow. Call /calendar/auth-url first."
        raise RuntimeError(msg)
    flow = _pending_flow
    _pending_flow = None
    flow.fetch_token(code=code)
    creds = flow.credentials

    # Fetch user email via userinfo API.
    from googleapiclient.discovery import build  # noqa: PLC0415

    service = build("oauth2", "v2", credentials=creds)
    user_info = service.userinfo().get().execute()
    email = user_info.get("email", "")

    name = user_info.get("name", "")
    picture = user_info.get("picture", "")

    # Persist tokens + profile info.
    token_data = {
        "token": creds.token,
        "refresh_token": creds.refresh_token,
        "token_uri": creds.token_uri,
        "client_id": creds.client_id,
        "client_secret": creds.client_secret,
        "scopes": list(creds.scopes or []),
        "email": email,
        "name": name,
        "picture": picture,
    }
    _CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    _TOKENS_FILE.write_text(json.dumps(token_data))

    return {"email": email}


def get_credentials() -> Credentials | None:
    """Load stored credentials, auto-refresh if expired.

    Returns None if no tokens stored or tokens are revoked/invalid.
    """
    if not _TOKENS_FILE.exists():
        return None

    try:
        data = json.loads(_TOKENS_FILE.read_text())
    except (json.JSONDecodeError, OSError):
        return None

    creds = Credentials(
        token=data.get("token"),
        refresh_token=data.get("refresh_token"),
        token_uri=data.get("token_uri"),
        client_id=data.get("client_id"),
        client_secret=data.get("client_secret"),
        scopes=data.get("scopes"),
    )

    if creds.expired and creds.refresh_token:
        with _refresh_lock:
            try:
                creds.refresh(Request())
                # Persist refreshed token.
                data["token"] = creds.token
                _TOKENS_FILE.write_text(json.dumps(data))
            except Exception:  # noqa: BLE001
                # Refresh failed (revoked, network, etc.) — treat as disconnected.
                _TOKENS_FILE.unlink(missing_ok=True)
                return None

    if not creds.valid:
        return None

    return creds


def revoke_credentials() -> bool:
    """Revoke tokens at Google's endpoint and delete local file.

    Returns True if revocation succeeded or tokens didn't exist.
    """
    import urllib.parse  # noqa: PLC0415
    import urllib.request  # noqa: PLC0415

    creds = get_credentials()
    revoked = True

    if creds and creds.token:
        try:
            body = urllib.parse.urlencode({"token": creds.token}).encode()
            req = urllib.request.Request(
                "https://oauth2.googleapis.com/revoke",
                data=body,
                headers={"Content-Type": "application/x-www-form-urlencoded"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=10) as resp:  # noqa: S310
                revoked = resp.status == 200  # noqa: PLR2004
        except Exception:  # noqa: BLE001
            revoked = False

    _TOKENS_FILE.unlink(missing_ok=True)
    return revoked


def get_profile() -> dict:
    """Return stored profile info (name, email, picture).

    If name or picture are missing, attempt to re-fetch from Google.

    Returns:
        {"name": str, "email": str, "picture": str | None}
    """
    if not _TOKENS_FILE.exists():
        return {"name": "", "email": "", "picture": None}

    try:
        data = json.loads(_TOKENS_FILE.read_text())
    except (json.JSONDecodeError, OSError):
        return {"name": "", "email": "", "picture": None}

    # If profile info is missing, try re-fetching from Google.
    if not data.get("name") or not data.get("picture"):
        creds = get_credentials()
        if creds is not None:
            try:
                from googleapiclient.discovery import build  # noqa: PLC0415

                service = build("oauth2", "v2", credentials=creds)
                user_info = service.userinfo().get().execute()
                if user_info.get("name"):
                    data["name"] = user_info["name"]
                if user_info.get("picture"):
                    data["picture"] = user_info["picture"]
                _TOKENS_FILE.write_text(json.dumps(data))
            except Exception:  # noqa: BLE001
                pass  # Fall through with whatever we have.

    return {
        "name": data.get("name", ""),
        "email": data.get("email", ""),
        "picture": data.get("picture") or None,
    }


def get_calendar_status() -> dict:
    """Fast connection check — reads file only, no network.

    Returns:
        {"connected": bool, "email": str | None}
    """
    if not _TOKENS_FILE.exists():
        return {"connected": False, "email": None}

    try:
        data = json.loads(_TOKENS_FILE.read_text())
        return {"connected": True, "email": data.get("email")}
    except (json.JSONDecodeError, OSError):
        return {"connected": False, "email": None}


def find_events(started_at: str, ended_at: str) -> list[dict]:
    """Query Google Calendar for events overlapping a recording window.

    Returns list sorted by overlap duration (most overlap first):
        [{"title": str, "attendees": list[str], "start": str, "end": str}, ...]
    """
    creds = get_credentials()
    if creds is None:
        return []

    try:
        rec_start = datetime.fromisoformat(started_at)
        rec_end = datetime.fromisoformat(ended_at)
    except (ValueError, TypeError):
        return []

    # Query with a small buffer to catch events that barely overlap.
    buffer = timedelta(minutes=5)
    time_min = rec_start - buffer
    time_max = rec_end + buffer
    time_min_str = time_min.isoformat() + ("Z" if time_min.tzinfo is None else "")
    time_max_str = time_max.isoformat() + ("Z" if time_max.tzinfo is None else "")

    from googleapiclient.discovery import build  # noqa: PLC0415

    try:
        service: Resource = build("calendar", "v3", credentials=creds)
        events_result = (
            service.events()
            .list(
                calendarId="primary",
                timeMin=time_min_str,
                timeMax=time_max_str,
                singleEvents=True,
                orderBy="startTime",
                maxResults=10,
            )
            .execute()
        )
    except Exception:  # noqa: BLE001
        return []

    items = events_result.get("items", [])
    if not items:
        return []

    results = []
    for event in items:
        # Parse event start/end (dateTime for timed events, date for all-day).
        evt_start_str = event.get("start", {}).get("dateTime") or event.get("start", {}).get("date", "")
        evt_end_str = event.get("end", {}).get("dateTime") or event.get("end", {}).get("date", "")
        try:
            evt_start = datetime.fromisoformat(evt_start_str)
            evt_end = datetime.fromisoformat(evt_end_str)
        except (ValueError, TypeError):
            continue

        # Calculate overlap between recording window and event.
        overlap_start = max(rec_start, evt_start)
        overlap_end = min(rec_end, evt_end)
        overlap_sec = max(0, (overlap_end - overlap_start).total_seconds())
        if overlap_sec <= 0:
            continue

        attendees = [
            a.get("email", "") for a in event.get("attendees", []) if a.get("email")
        ]
        results.append({
            "title": event.get("summary", "Untitled"),
            "attendees": attendees,
            "start": evt_start_str,
            "end": evt_end_str,
            "_overlap": overlap_sec,
        })

    # Sort by overlap descending — first entry = primary event.
    results.sort(key=lambda e: e["_overlap"], reverse=True)

    # Strip internal sort key before returning.
    for r in results:
        del r["_overlap"]

    return results


def find_event(started_at: str, window_minutes: int = 30) -> dict | None:
    """Backward-compat wrapper: returns first overlapping event or None."""
    try:
        dt = datetime.fromisoformat(started_at)
    except (ValueError, TypeError):
        return None
    ended_at = (dt + timedelta(minutes=window_minutes)).isoformat()
    events = find_events(started_at, ended_at)
    if not events:
        return None
    return {"title": events[0]["title"], "attendees": events[0]["attendees"]}
