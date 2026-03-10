# Data Flows

## Recording → Transcription

The core loop. User records a meeting, app transcribes it with speaker attribution.

```
User clicks Record
  → Swift: POST /record/start
  → Server: spawns detached subprocess recording mic to WAV (16kHz mono PCM)
  → Swift: polls /health every 3s, updates elapsed timer via RunLoop.main

User clicks Stop
  → Swift: sets stoppingRecording flag (prevents health poll race condition)
  → Swift: POST /record/stop
  → Server: signals subprocess via SIGTERM, waits for WAV write, returns:
      {wav_path: "/tmp/.../recording.wav", duration_sec: 13.5}
  → Swift: creates Meeting with current user as first speaker, saves to JSON
  → Swift: shows "Transcribing..." state, tray icon → writing animation

  → Swift: POST /transcribe-diarize (uploads WAV as multipart, 5min timeout)
  → Server ML pipeline:
      1. senko diarization → speaker segments + 192-dim centroids
      2. parakeet transcription → timestamped text
      3. merge diarization with transcription
      4. match centroids to enrolled speakers (cosine similarity)
  → Server returns:
      {segments: [{speaker, text, start, end}, ...], speakers: [...]}
  → Swift: populates meeting.segments, merges speakers list, saves to JSON
  → Swift: clears "Transcribing..." state, tray icon → idle
```

### Race Condition Handling

Health polling (every 3s) can detect recording stopped before the explicit `POST /record/stop` returns. Without protection, the health poll would create a meeting with no WAV path (skipping transcription), and the explicit stop would be blocked by the duplicate guard.

Fix: `stoppingRecording` flag. When true, health poll skips the "recording ended" logic. The explicit stop always wins.

## Speaker Enrollment

Enroll a voice so future transcriptions can identify the speaker by name.

```
User enters name + records voice clip
  → Swift: AVAudioRecorder captures WAV (16kHz, mono, PCM)
  → Swift: POST /speakers (multipart: audio file + JSON metadata with name)
  → Server: compute_embedding(audio) → 192-dim vector via senko
  → Server: save to ~/.config/scribe/speakers.json
  → Swift: refreshes speaker list

Future transcriptions:
  → /transcribe-diarize loads all enrolled speakers
  → Cosine similarity between meeting centroids and enrolled embeddings
  → Matched speakers get real names; unmatched stay as SPEAKER_00, SPEAKER_01
```

## OAuth (Google Calendar)

Connect Google account for profile photo and future calendar integration.

```
User clicks "Connect" on Account tab
  → Swift: GET /calendar/auth-url
  → Server: builds Google OAuth URL with scopes:
      - calendar.events.readonly
      - userinfo.email
      - userinfo.profile
      - openid
  → Swift: opens URL in default browser via NSWorkspace

  → User authorizes in browser
  → Browser redirects to http://127.0.0.1:7331/oauth/callback?code=...
  → Server: exchanges code for tokens via Google API
  → Server: fetches userinfo (name, email, picture)
  → Server: stores everything in ~/.config/scribe/calendar_tokens.json
  → Server: returns HTML success page to browser

  → Swift: polls GET /calendar/status every 2s (up to 60 attempts)
  → When connected=true: fetches GET /calendar/profile
  → Downloads profile image via URLSession (not AsyncImage — sandbox issue)
  → Stores as NSImage in AppState.profileImage
```

## Meeting Persistence

Meetings persist across app restarts as JSON.

```
Location: {savePath}/meetings.json  (default ~/Documents/Scribe/)
Format: JSON array of Meeting objects (ISO 8601 dates)
Saves on: meeting created, transcription complete, speaker reassigned
Loads on: AppState.init()
```

Meeting model includes: id, title, date, duration, speakers, segments, hasUnknownSpeakers, filePath.
