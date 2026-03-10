# API Reference

All endpoints served by the Python server at `http://127.0.0.1:7331`.

## Health

### GET /health

```json
→ {"status": "ok", "recording": false, "uptime_sec": 3600}
```

## Recording

### POST /record/start

```json
← {"title": "Weekly Standup"}
→ {"status": "recording", "title": "Weekly Standup"}
```

Returns 409 if already recording.

### POST /record/stop

```json
→ {"status": "stopped", "wav_path": "/tmp/.../recording.wav", "duration_sec": 13.5}
```

Returns 409 if not recording.

### GET /record/status

```json
→ {"recording": true, "title": "Weekly Standup", "elapsed_sec": 42.5}
→ {"recording": false}
```

## Transcription

### POST /transcribe

Multipart: `audio` field (WAV file). No speaker attribution.

```json
→ {"segments": [{"text": "Hello world", "start": 0.0, "end": 2.5}]}
```

### POST /transcribe-diarize

Multipart: `audio` field (WAV file), optional `metadata` field (JSON with `enrolled_speakers` or `attendee_emails`).

```json
→ {
    "segments": [
      {"speaker": "Skylar", "text": "Hey everyone", "start": 0.32, "end": 3.52},
      {"speaker": "SPEAKER_01", "text": "Hi there", "start": 3.52, "end": 5.0}
    ],
    "speakers": ["SPEAKER_01", "Skylar"],
    "speaker_centroids": [
      {"speaker": "Skylar", "embedding": [0.066, 0.368, ...]},
      {"speaker": "SPEAKER_01", "embedding": [0.158, 0.151, ...]}
    ]
  }
```

This is the primary transcription endpoint. Can take 10-30s+ depending on recording length. Speaker names are matched against enrolled voices; unmatched speakers get `SPEAKER_XX` labels.

### POST /compute-embedding

Multipart: `audio` field. Returns raw 192-dim speaker embedding.

```json
→ {"embedding": [0.066, 0.368, ...], "dimension": 192}
```

## Speakers

### GET /speakers

```json
→ {"speakers": [{"name": "Skylar"}, {"name": "Alice"}]}
```

### POST /speakers

Multipart: `audio` field (voice clip), `metadata` field (JSON with `name`).

```json
→ {"name": "Skylar", "status": "enrolled"}
```

### POST /speakers/enroll-embedding

JSON body. Enroll from a pre-computed embedding (e.g., from a previous meeting's centroid).

```json
← {"name": "Skylar", "embedding": [0.066, ...], "email": "skylar@example.com"}
→ {"name": "Skylar", "status": "enrolled"}
```

### DELETE /speakers/{name}

```json
→ {"status": "deleted"}
```

## Calendar / OAuth

### GET /calendar/auth-url

```json
→ {"url": "https://accounts.google.com/o/oauth2/..."}
```

### GET /calendar/status

```json
→ {"connected": true, "email": "skylar@gmail.com"}
→ {"connected": false, "email": null}
```

### GET /calendar/profile

Returns profile data. Auto-fetches from Google if name/picture are missing from stored tokens.

```json
→ {"name": "Skylar Barrera", "email": "skylar@gmail.com", "picture": "https://lh3.googleusercontent.com/..."}
```

### POST /calendar/disconnect

```json
→ {"status": "disconnected"}
```

### GET /oauth/callback?code=...

Browser redirect endpoint. Returns HTML (not JSON). User never calls this directly.
