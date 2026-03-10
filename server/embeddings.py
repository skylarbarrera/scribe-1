"""Speaker embedding computation and matching via senko's CAM++ centroids."""

from __future__ import annotations

from typing import TYPE_CHECKING

import numpy as np

from scribe import ScribeError, _create_diarizer, prepare_audio

if TYPE_CHECKING:
    from pathlib import Path


def compute_embedding(audio_path: Path) -> list[float]:
    """Compute a speaker embedding from a short audio clip.

    Runs senko diarization on the clip and extracts the dominant speaker's
    centroid (192-dim CAM++ vector).

    Args:
        audio_path: Path to an audio file (any format ffmpeg can read).

    Returns:
        192-dim embedding as a list of floats.

    Raises:
        ScribeError: If no speech is detected or diarization fails.
    """
    diarizer = _create_diarizer()

    with prepare_audio(audio_path) as wav_path:
        result = diarizer.diarize(str(wav_path))

    if result is None:
        msg = "No speech detected in audio clip"
        raise ScribeError(msg)

    centroids: dict[str, np.ndarray] = result["speaker_centroids"]
    if not centroids:
        msg = "Diarization produced no speaker centroids"
        raise ScribeError(msg)

    # Pick the speaker with the most merged segments (dominant speaker).
    merged = result["merged_segments"]
    speaker_counts: dict[str, int] = {}
    for seg in merged:
        spk = seg["speaker"]
        speaker_counts[spk] = speaker_counts.get(spk, 0) + 1

    dominant = max(speaker_counts, key=speaker_counts.get)  # type: ignore[arg-type]
    if dominant not in centroids:
        # Fall back to first centroid.
        dominant = next(iter(centroids))

    return centroids[dominant].tolist()


def match_speakers(
    diarized_centroids: dict[str, np.ndarray],
    enrolled: list[dict[str, object]],
    *,
    threshold: float = 0.5,
) -> dict[str, str]:
    """Match diarized speaker labels to enrolled speaker names.

    Uses senko.speaker_similarity (cosine similarity on CAM++ centroids).

    Args:
        diarized_centroids: Speaker label -> centroid from senko diarization.
        enrolled: List of {"name": str, "embedding": list[float]} dicts.
        threshold: Minimum similarity to accept a match.

    Returns:
        Mapping of diarized speaker label -> enrolled speaker name for matches.
    """
    import senko  # noqa: PLC0415

    if not enrolled or not diarized_centroids:
        return {}

    label_map: dict[str, str] = {}
    used_names: set[str] = set()

    # For each enrolled speaker, find the best matching diarized centroid.
    # Greedy assignment: highest similarity first.
    pairs: list[tuple[float, str, str]] = []
    for entry in enrolled:
        name = str(entry["name"])
        emb = np.asarray(entry["embedding"], dtype=np.float64)
        for label, centroid in diarized_centroids.items():
            sim = float(senko.speaker_similarity(emb, centroid))
            pairs.append((sim, label, name))

    # Sort by similarity descending and greedily assign.
    pairs.sort(key=lambda t: t[0], reverse=True)
    used_labels: set[str] = set()

    for sim, label, name in pairs:
        if label in used_labels or name in used_names:
            continue
        if sim >= threshold:
            label_map[label] = name
            used_labels.add(label)
            used_names.add(name)

    return label_map
