# Swift App

Native macOS menu bar app. No dock icon, no main window. Lives entirely in an `NSPopover` anchored to an `NSStatusItem` tray icon.

## State Management

`AppState` is the single `@Observable` source of truth, injected into the view hierarchy via `.environment()`:

| Property | Type | Purpose |
|----------|------|---------|
| `serverOnline` | Bool | Health poll result |
| `recording` | Bool | Active recording state |
| `transcribing` | Bool | Transcription in progress |
| `calendarConnected` | Bool | Google OAuth status |
| `calendarEmail` | String? | Signed-in email |
| `profileName` | String? | Google profile name |
| `profileImage` | NSImage? | Downloaded profile photo |
| `speakers` | [Speaker] | Enrolled voice profiles |
| `meetings` | [Meeting] | All meetings (persisted) |
| `savePath` | String | Storage location (`@AppStorage`) |

### Polling & Timers

- **Health poll**: Every 3s via `Timer.scheduledTimer`. Detects server online/offline and recording state changes.
- **Recording timer**: `RunLoop.main` timer every 0.5s. Computes elapsed from `Date().timeIntervalSince(recordingStartDate)`.

## File Layout

```
Scribe/
├── ScribeApp.swift              # @main, AppDelegate, NSStatusItem, tray icon animation
├── API/
│   └── ScribeAPI.swift          # Actor-isolated URLSession client, all endpoints
├── Models/
│   ├── AppState.swift           # Central state, recording lifecycle, persistence
│   ├── Meeting.swift            # Meeting + TranscriptSegment (Codable)
│   └── Speaker.swift            # Speaker model
├── Views/
│   ├── PopoverView.swift        # Tab container, header with logo/record/stop, dark tab bar
│   ├── MeetingsTab.swift        # NavigationStack: meeting list → detail
│   ├── MeetingDetail.swift      # Transcript, speaker assignment, file path
│   ├── VoicesTab.swift          # Speaker list, enrollment form
│   └── AccountTab.swift         # Profile, stats, settings, OAuth
├── ViewModels/
│   ├── MeetingsViewModel.swift  # Speaker assignment, formatting helpers
│   ├── VoicesViewModel.swift    # Enrollment flow state
│   └── AccountViewModel.swift   # NSOpenPanel for save location
├── Components/
│   ├── AvatarView.swift         # Circle avatar (initials or profile NSImage), AvatarStack
│   ├── StatBox.swift            # Stat card (icon + number + label)
│   └── StatusBadge.swift        # Online/offline dot, RecordingBadge
└── Utilities/
    ├── AudioRecorder.swift      # AVAudioRecorder wrapper (16kHz WAV)
    └── AvatarColor.swift        # Deterministic name → color + initials
```

## Key Patterns

### Menu Bar App (No Dock Icon)

- `LSUIElement = YES` in Info.plist
- `NSApp.setActivationPolicy(.accessory)` in `applicationDidFinishLaunching`
- `NSStatusItem` with `NSStatusItem.squareLength`
- Left-click toggles `NSPopover` (`.transient` behavior)

### Frosted Glass

```swift
let vibrancy = NSVisualEffectView(frame: frameView.bounds)
vibrancy.material = .popover
vibrancy.blendingMode = .behindWindow
vibrancy.state = .active
frameView.addSubview(vibrancy, positioned: .below, relativeTo: nil)
```

Plus `.background(.ultraThinMaterial)` on the SwiftUI `PopoverView`.

### Tray Icon Animation

Three states: idle, listening (recording), writing (transcribing).

Asset catalog frames cycle via `Timer`:
- **Idle**: Static `TrayIcon` (22x22, template rendering)
- **Listening**: `ListeningFrame1-3` at 250ms intervals
- **Writing**: `WritingFrame1-3` at 300ms intervals

The popover header icon also animates reactively using a computed `headerIconName` property driven by `state.recordingElapsed` and `state.transcribing`.

### Navigation in Popover

`NavigationStack` with `navigationDestination(for: UUID.self)`. Native toolbar is hidden inside popovers, so `MeetingDetail` has a custom back button:

```swift
.navigationBarBackButtonHidden(true)
// Custom HStack with chevron.left + "Back" button calling dismiss()
```

### Meeting Persistence

JSON at `{savePath}/meetings.json`. Uses ISO 8601 date encoding. Saved atomically on:
- Meeting created (after recording stops)
- Transcription completes (segments populated)
- Speaker reassigned in detail view

### Profile Images

`AsyncImage` doesn't work reliably in non-sandboxed macOS apps. Profile photos are fetched manually:

```swift
let (data, _) = try await URLSession.shared.data(from: url)
profileImage = NSImage(data: data)
```

### Recording Race Condition

Health polling every 3s can detect recording stopped before the explicit `POST /record/stop` returns. The `stoppingRecording` flag prevents the health poll from creating a duplicate meeting with no WAV path (which would skip transcription).

## Asset Catalog

| Asset | Size | Purpose |
|-------|------|---------|
| `TrayIcon` | 22x22 | Idle tray state |
| `ListeningFrame1-3` | 22x22 | Recording animation (ear wiggle) |
| `WritingFrame1-3` | 22x22 | Transcribing animation (eye scan) |
| `AppIcon` | Standard | App icon |

All tray icons use template rendering (adapts to light/dark menu bar).
