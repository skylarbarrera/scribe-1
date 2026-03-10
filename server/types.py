"""TypedDict definitions for all request/response shapes."""

from __future__ import annotations

from typing import TypedDict

# --- Request types ---


class EnrolledSpeaker(TypedDict):
    """A speaker with a pre-computed embedding for matching."""

    name: str
    embedding: list[float]


class TranscribeDiarizeRequest(TypedDict, total=False):
    """Metadata sent alongside audio for diarized transcription."""

    enrolled_speakers: list[EnrolledSpeaker]


class RecordStartRequest(TypedDict, total=False):
    """Body for POST /record/start."""

    title: str


# --- Response segment types ---


class TranscriptSegment(TypedDict):
    """A single transcription segment (no speaker)."""

    text: str
    start: float
    end: float


class DiarizedSegment(TypedDict):
    """A transcription segment attributed to a speaker."""

    speaker: str
    text: str
    start: float
    end: float


class SpeakerCentroid(TypedDict):
    """A speaker's centroid embedding returned from diarization."""

    speaker: str
    embedding: list[float]


# --- Response types ---


class TranscribeResponse(TypedDict):
    """Response from POST /transcribe."""

    segments: list[TranscriptSegment]


class TranscribeDiarizeResponse(TypedDict):
    """Response from POST /transcribe-diarize."""

    segments: list[DiarizedSegment]
    speakers: list[str]
    speaker_centroids: list[SpeakerCentroid]


class EmbeddingResponse(TypedDict):
    """Response from POST /compute-embedding."""

    embedding: list[float]
    dimension: int


class HealthResponse(TypedDict):
    """Response from GET /health."""

    status: str
    models_loaded: bool
    recording: bool
    uptime_sec: int


class RecordStartResponse(TypedDict):
    """Response from POST /record/start."""

    status: str
    title: str


class RecordStopResponse(TypedDict):
    """Response from POST /record/stop."""

    status: str
    wav_path: str
    duration_sec: float


class RecordStatusResponse(TypedDict):
    """Response from GET /record/status."""

    recording: bool
    title: str
    elapsed_sec: float


class ErrorResponse(TypedDict):
    """Standard error response."""

    error: str
