# Meeting Notes & Summaries via Apple Foundation Models

## Context

Scribe records and transcribes meetings with speaker diarization but has no summarization. We want to auto-generate meeting summaries + action items after transcription completes, using Apple's on-device Foundation Models via the Python SDK (`apple-fm-sdk`). This keeps everything local and private — no cloud APIs.

**Key constraint:** The on-device model has a **4,096 token context window** (input + output combined). A 30-minute meeting transcript can be 10K+ tokens, so we need speaker-aware chunked summarization (map-reduce).

**Requires:** macOS 26 (Tahoe), Apple Silicon, `apple-fm-sdk` Python package.

---

## Architecture

```
Transcription completes (existing)
        ↓
Swift calls POST /summarize  (new)
        ↓
Python server chunks transcript by speaker turns
        ↓
Map: summarize each chunk via apple-fm-sdk
        ↓
Reduce: combine chunk summaries → final summary + action items
        ↓
Response → Swift stores in Meeting model → UI displays
```

All summarization runs in the Python server (fits existing pattern — server handles all ML).

---

## Implementation

### 1. Add `apple-fm-sdk` dependency

**File:** `pyproject.toml`

Add `apple-fm-sdk` to dependencies. Since it requires macOS 26, gate it as optional or document the requirement.

### 2. Create summarization module

**New file:** `server/summarizer.py`

#### Speaker-aware chunking

Transcript segments are already structured as `{speaker, text, start, end}` — we chunk by grouping segments, never splitting mid-turn:

```python
def chunk_transcript(segments: list[dict], max_tokens: int = 2500) -> list[str]:
    """Group segments into chunks that fit the token budget.

    - Format each segment as "[Speaker] text"
    - Estimate tokens at ~4 chars/token
    - Never split mid-segment
    - Overlap: carry last 2 segments into next chunk for speaker continuity
    - Prepend participant list to each chunk
    """
```

**Token budget per chunk (4K total):**

| Component | Tokens |
|-----------|--------|
| System prompt | ~200 |
| Chunk header + content | ~2500 |
| Output (summary) | ~1000 |
| Buffer | ~300 |

**Short meeting optimization:** If total transcript fits in ~2500 tokens, skip chunking entirely and summarize in a single pass.

#### Map-reduce summarization

```python
async def summarize_meeting(segments: list[dict]) -> dict:
    """Full map-reduce pipeline.

    Returns: {"summary": str, "action_items": list[str]}
    """
```

**Map phase** — for each chunk:

```
System: You are summarizing a portion of a meeting transcript.
Attribute key points to the speakers who made them.
Be concise — use 2-3 sentences per topic discussed.

User: Participants: Alice, Bob, Charlie
[Alice] Good morning everyone...
[Bob] I finished the API integration...
```

**Reduce phase** — combine chunk summaries:

```
System: Combine these meeting segment summaries into one cohesive
meeting summary. Then extract action items with owners.

User: [Segment summaries joined]
```

**Action item extraction** (in reduce prompt):

```
Format action items as:
- [Owner] Description of action item
```

#### Availability check

```python
def is_summarization_available() -> bool:
    """Check if apple-fm-sdk is installed and model is available."""
    try:
        import apple_fm_sdk as fm
        model = fm.SystemLanguageModel()
        available, _ = model.is_available()
        return available
    except ImportError:
        return False
```

### 3. Add server endpoint

**File:** `server/handlers.py` — add `handle_summarize`

```python
def handle_summarize(handler: ScribeHandler) -> None:
    """POST /summarize — generate meeting summary from transcript segments."""
    body = handler.read_json_body()
    segments = body.get("segments", [])

    if not segments:
        handler.send_json(400, {"error": "No segments provided."})
        return

    result = asyncio.run(summarize_meeting(segments))
    handler.send_json(200, result)
```

**File:** `server/app.py` — register route in `do_POST`:

```python
elif self.path == "/summarize":
    handle_summarize(self)
```

Note: The server uses `http.server.BaseHTTPRequestHandler` (synchronous). We'll need `asyncio.run()` to bridge the async `apple-fm-sdk` calls.

### 4. Extend Meeting model

**File:** `Scribe/Models/Meeting.swift`

Add optional fields (backward-compatible with existing JSON):

```swift
var summary: String?
var actionItems: [String]?
```

Since these are optional and `Codable`, old `meetings.json` files decode fine (fields default to `nil`).

### 5. Add API client method

**File:** `Scribe/API/ScribeAPI.swift`

```swift
struct SummarizeResponse: Codable {
    let summary: String
    let actionItems: [String]?

    enum CodingKeys: String, CodingKey {
        case summary
        case actionItems = "action_items"
    }
}

func summarizeMeeting(segments: [Meeting.TranscriptSegment]) async throws -> SummarizeResponse {
    // POST JSON to /summarize with segments array
}
```

### 6. Trigger summarization after transcription

**File:** `Scribe/Models/AppState.swift` — in `runTranscription()`, after segments are populated (line ~225):

```swift
// After segments + speakers are set, before saveMeetings():
do {
    let summaryResult = try await ScribeAPI.shared.summarizeMeeting(
        segments: meetings[idx].segments
    )
    meetings[idx].summary = summaryResult.summary
    meetings[idx].actionItems = summaryResult.actionItems
} catch {
    // Summarization failed — meeting saved without summary (non-blocking)
}

saveMeetings()
```

Add a `summarizing` state var (like `transcribing`) for UI feedback.

### 7. Display summary in MeetingDetail

**File:** `Scribe/Views/MeetingDetail.swift`

Insert between the file path section and the transcript divider (around line 84):

```swift
// Summary section
if let summary = meeting.summary {
    VStack(alignment: .leading, spacing: 8) {
        Text("Summary")
            .font(.system(size: 15, weight: .semibold))
        Text(summary)
            .font(.system(size: 13))
            .foregroundStyle(.primary)
            .textSelection(.enabled)
    }
    .padding(.horizontal, 12)
}

// Action items
if let items = meeting.actionItems, !items.isEmpty {
    VStack(alignment: .leading, spacing: 6) {
        Text("Action Items")
            .font(.system(size: 15, weight: .semibold))
        ForEach(items, id: \.self) { item in
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Text(item)
                    .font(.system(size: 13))
            }
        }
    }
    .padding(.horizontal, 12)
}

ListDivider(leadingInset: 0)  // existing divider before transcript
```

---

## Files to modify

| File | Change | Complexity |
|------|--------|------------|
| `pyproject.toml` | Add `apple-fm-sdk` dependency | Low |
| `server/summarizer.py` | **New** — chunking + map-reduce summarization | High |
| `server/handlers.py` | Add `handle_summarize` | Low |
| `server/app.py` | Register `/summarize` route | Low |
| `Scribe/Models/Meeting.swift` | Add `summary`, `actionItems` fields | Low |
| `Scribe/API/ScribeAPI.swift` | Add `SummarizeResponse` + `summarizeMeeting()` | Low |
| `Scribe/Models/AppState.swift` | Call summarize after transcription, add `summarizing` state | Medium |
| `Scribe/Views/MeetingDetail.swift` | Display summary + action items sections | Medium |

---

## Verification

1. **Unit test chunking** — verify segments split at turn boundaries, never mid-segment; overlap works; short transcripts skip chunking
2. **Unit test summarizer** — mock `apple-fm-sdk` responses, verify map-reduce produces expected output structure
3. **Integration test endpoint** — POST segments to `/summarize`, verify response shape `{summary, action_items}`
4. **Manual E2E** — record a short meeting, let it transcribe, verify summary appears in MeetingDetail
5. **Edge cases** — empty transcript (skip), single segment (no chunking), very long meeting (multiple map rounds)
6. **Backward compat** — load old `meetings.json` without summary fields, verify no crash

---

## Open considerations

- **macOS 26 gating:** The server should gracefully handle `apple-fm-sdk` not being available (pre-macOS 26). The `/summarize` endpoint returns a clear error, and Swift skips the call if the server reports unavailability.
- **Async bridging:** The HTTP server is synchronous (`BaseHTTPRequestHandler`). We need to bridge async `apple-fm-sdk` calls — `asyncio.run()` works since there's no existing event loop in the handler threads.
- **Re-summarize button:** Future enhancement — add a button in MeetingDetail to re-generate the summary (useful after speaker reassignment changes the transcript).

---

## Apple Foundation Models Python SDK Reference

- **Package:** `pip install apple-fm-sdk` ([GitHub](https://github.com/apple/python-apple-fm-sdk))
- **Requires:** macOS 26, Apple Silicon, Xcode 26+, Apple Intelligence enabled
- **Context window:** 4,096 tokens total (input + output)
- **Capabilities:** Summarization, entity extraction, structured output (`@fm.generable`), tool calling, streaming
- **Note:** Positioned as evaluation/testing tool, but runs the same on-device model as the Swift framework

### Basic usage

```python
import apple_fm_sdk as fm

model = fm.SystemLanguageModel()
session = fm.LanguageModelSession(
    model=model,
    instructions="You are a meeting summarizer."
)
response = await session.respond(prompt="Summarize this transcript...")
```
