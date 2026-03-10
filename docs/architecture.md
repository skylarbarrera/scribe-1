# Architecture

## Overview

Whisker is two processes communicating over HTTP on localhost:

```
┌─────────────────────────────┐
│  Swift Menu Bar App         │
│  (NSStatusItem + NSPopover) │
│                             │
│  PopoverView                │
│   ├── MeetingsTab           │
│   ├── VoicesTab             │
│   └── AccountTab            │
│                             │
│  AppState (@Observable)     │
│   ├── health polling (3s)   │
│   ├── recording lifecycle   │
│   └── meeting persistence   │
│                             │
│  ScribeAPI (actor)          │
│   └── URLSession → :7331    │
└──────────┬──────────────────┘
           │ HTTP
┌──────────▼──────────────────┐
│  Python Server              │
│  (ThreadingHTTPServer)      │
│  127.0.0.1:7331             │
│                             │
│  handlers.py → routes       │
│  recorder.py → mic capture  │
│  scribe.py   → ML pipeline  │
│  speakers.py → embeddings   │
│  calendar.py → Google OAuth │
└─────────────────────────────┘
```

**Swift app** — Native macOS menu bar app. No dock icon. Lives in an `NSPopover` anchored to the tray icon. Three tabs: Meetings, Voices, Account. Handles all UI, local meeting storage, and user interaction.

**Python server** — Stateless HTTP server. Owns all ML inference (transcription, diarization, speaker embeddings), mic recording (via subprocess), speaker enrollment storage, and Google OAuth token management.

## Why Two Processes

The ML models (senko for diarization, parakeet for transcription) run on Python with CoreML/MLX on Apple Silicon. The UI is native SwiftUI. They communicate over a simple HTTP API — no IPC, no shared memory, no FFI.

This means either can be restarted independently. The Swift app handles server unavailability gracefully (health polling, offline badge).

## Component Map

| Component | Language | Responsibility |
|-----------|----------|----------------|
| `Scribe/` | Swift | UI, state management, meeting persistence |
| `ScribeAPI` | Swift | HTTP client (actor-isolated, async/await) |
| `AppState` | Swift | Shared observable state, polling, recording lifecycle |
| `server/app.py` | Python | HTTP routing, multipart parsing |
| `server/handlers.py` | Python | Endpoint logic |
| `server/recorder.py` | Python | Mic recording via sounddevice subprocess |
| `scribe.py` | Python | ML pipeline: audio prep → diarize → transcribe → merge |
| `server/speakers.py` | Python | Speaker embedding storage + lookup |
| `server/calendar.py` | Python | Google OAuth flow + token persistence |
| `server/embeddings.py` | Python | Senko diarizer init + cosine speaker matching |
