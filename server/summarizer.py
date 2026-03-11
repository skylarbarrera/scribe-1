"""On-device meeting summarization via Apple Foundation Models.

Uses a map-reduce approach to handle transcripts that exceed the 4K token context
window. Gracefully degrades when apple-fm-sdk is unavailable (pre-macOS 26).
"""

from __future__ import annotations

import asyncio
import re

from scribe import ScribeError

# ---------------------------------------------------------------------------
# Availability check
# ---------------------------------------------------------------------------


def is_summarization_available() -> bool:
    """Return True if apple-fm-sdk is installed and the on-device model is ready."""
    try:
        import apple_fm_sdk as fm  # noqa: PLC0415

        model = fm.SystemLanguageModel()
        available, _ = model.is_available()
        return available  # type: ignore[no-any-return]
    except Exception:  # noqa: BLE001
        return False


# ---------------------------------------------------------------------------
# Chunking
# ---------------------------------------------------------------------------

_CHARS_PER_TOKEN = 4


def chunk_transcript(segments: list[dict], max_tokens: int = 2500) -> list[str]:
    """Group speaker-turn segments into token-budget chunks.

    Each chunk is formatted as::

        Participants: Alice, Bob
        [Alice] Good morning everyone.
        [Bob] I finished the API integration.

    Args:
        segments: List of ``{speaker, text, ...}`` dicts.
        max_tokens: Approximate token budget per chunk (4 chars/token).

    Returns:
        List of formatted chunk strings.  Never splits mid-turn.
        Consecutive chunks share a 2-segment overlap for speaker continuity.
    """
    if not segments:
        return []

    max_chars = max_tokens * _CHARS_PER_TOKEN

    # Pre-format each segment as "[Speaker] text".
    formatted: list[str] = []
    for seg in segments:
        speaker = seg.get("speaker", "Unknown")
        text = seg.get("text", "").strip()
        formatted.append(f"[{speaker}] {text}")

    # Collect unique speakers for the header.
    all_speakers = list(dict.fromkeys(seg.get("speaker", "Unknown") for seg in segments))
    header = f"Participants: {', '.join(all_speakers)}\n"
    header_chars = len(header)

    chunks: list[str] = []
    start = 0

    while start < len(formatted):
        budget = max_chars - header_chars
        lines: list[str] = []
        chars = 0

        i = start
        while i < len(formatted):
            line_chars = len(formatted[i]) + 1  # +1 for newline
            if chars + line_chars > budget and lines:
                break
            lines.append(formatted[i])
            chars += line_chars
            i += 1

        chunks.append(header + "\n".join(lines))

        # Advance with 2-segment overlap.
        next_start = i
        start = max(next_start - 2, start + 1) if next_start < len(formatted) else next_start

    return chunks


# ---------------------------------------------------------------------------
# Prompts
# ---------------------------------------------------------------------------

_MAP_INSTRUCTIONS = (
    "You are summarizing a portion of a meeting transcript. "
    "Attribute key points to the speakers who made them. "
    "Be concise — use 2-3 sentences per topic discussed."
)

_REDUCE_INSTRUCTIONS = (
    "Combine these meeting segment summaries into one cohesive meeting summary. "
    "Then extract action items with owners.\n\n"
    "Format your response exactly as:\n"
    "SUMMARY:\n<summary text>\n\n"
    "ACTION ITEMS:\n- [Owner] Description\n- [Owner] Description"
)

_SINGLE_PASS_INSTRUCTIONS = (
    "Summarize this meeting transcript. Attribute key points to speakers. "
    "Then extract action items with owners.\n\n"
    "Format your response exactly as:\n"
    "SUMMARY:\n<summary text>\n\n"
    "ACTION ITEMS:\n- [Owner] Description\n- [Owner] Description"
)


# ---------------------------------------------------------------------------
# Map-reduce pipeline
# ---------------------------------------------------------------------------


def _parse_summary_response(text: str) -> dict:
    """Parse a SUMMARY: / ACTION ITEMS: formatted response.

    Returns:
        ``{"summary": str, "action_items": list[str]}``
    """
    summary = ""
    action_items: list[str] = []

    # Split on ACTION ITEMS: header.
    if "ACTION ITEMS:" in text:
        parts = text.split("ACTION ITEMS:", 1)
        summary_part = parts[0]
        items_part = parts[1]
    else:
        summary_part = text
        items_part = ""

    # Extract summary text.
    summary_part = summary_part.replace("SUMMARY:", "").strip()
    summary = summary_part

    # Extract bullet items.
    for line in items_part.strip().splitlines():
        line = line.strip()
        if line.startswith("- "):
            action_items.append(line[2:].strip())
        elif line.startswith("* "):
            action_items.append(line[2:].strip())
        elif re.match(r"^\[.+?\]", line):
            action_items.append(line.strip())

    return {"summary": summary, "action_items": action_items}


async def _call_model(instructions: str, prompt: str) -> str:
    """Call the Apple Foundation Model with the given instructions and prompt."""
    import apple_fm_sdk as fm  # noqa: PLC0415

    model = fm.SystemLanguageModel()
    session = fm.LanguageModelSession(model=model, instructions=instructions)
    response = await session.respond(prompt=prompt)
    return str(response)


async def _summarize_meeting_async(segments: list[dict]) -> dict:
    """Run the map-reduce summarization pipeline.

    Returns:
        ``{"summary": str, "action_items": list[str]}``

    Raises:
        ScribeError: If apple-fm-sdk is unavailable.
    """
    if not is_summarization_available():
        raise ScribeError("Summarization not available")

    if not segments:
        return {"summary": "", "action_items": []}

    # Build the full transcript to check length.
    chunks = chunk_transcript(segments)

    # Short path: single chunk → single pass.
    if len(chunks) == 1:
        response = await _call_model(_SINGLE_PASS_INSTRUCTIONS, chunks[0])
        return _parse_summary_response(response)

    # Map phase: summarize each chunk.
    chunk_summaries: list[str] = []
    for i, chunk in enumerate(chunks, 1):
        prompt = f"Segment {i} of {len(chunks)}:\n\n{chunk}"
        summary = await _call_model(_MAP_INSTRUCTIONS, prompt)
        chunk_summaries.append(summary)

    # Reduce phase: combine chunk summaries.
    combined = "\n\n---\n\n".join(
        f"Segment {i} summary:\n{s}" for i, s in enumerate(chunk_summaries, 1)
    )
    response = await _call_model(_REDUCE_INSTRUCTIONS, combined)
    return _parse_summary_response(response)


def summarize_meeting(segments: list[dict]) -> dict:
    """Synchronous wrapper for the async summarization pipeline.

    Args:
        segments: List of ``{speaker, text, start, end}`` dicts.

    Returns:
        ``{"summary": str, "action_items": list[str]}``

    Raises:
        ScribeError: If apple-fm-sdk is unavailable.
    """
    return asyncio.run(_summarize_meeting_async(segments))
