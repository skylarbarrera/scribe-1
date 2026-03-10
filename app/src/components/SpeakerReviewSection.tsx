import { useState } from "react";
import { enrollSpeakerEmbedding } from "../lib/api";
import { MOCK_REVIEW_DATA } from "../lib/mock-review-data";
import type { DiarizedSegment, SpeakerCentroid } from "../lib/types";

type Phase = "idle" | "reviewing" | "saved";

interface Assignment {
  displayName: string;
  email?: string;
}

const SPEAKER_COLORS: Record<string, string> = {
  Skylar: "bg-blue-100 text-blue-800",
  SPEAKER_01: "bg-amber-100 text-amber-800",
  SPEAKER_02: "bg-purple-100 text-purple-800",
};

function colorFor(speaker: string): string {
  return SPEAKER_COLORS[speaker] ?? "bg-gray-100 text-gray-700";
}

function nameFromEmail(email: string): string {
  const local = email.split("@")[0];
  return local.charAt(0).toUpperCase() + local.slice(1);
}

export function SpeakerReviewSection() {
  const [phase, setPhase] = useState<Phase>("idle");
  const [segments, setSegments] = useState<DiarizedSegment[]>([]);
  const [centroids, setCentroids] = useState<SpeakerCentroid[]>([]);
  const [assignments, setAssignments] = useState<Record<string, Assignment>>({});
  const [calendarTitle, setCalendarTitle] = useState("");
  const [attendees, setAttendees] = useState<string[]>([]);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const unknownSpeakers = [
    ...new Set(segments.map((s) => s.speaker).filter((s) => s.startsWith("SPEAKER_"))),
  ];

  // Attendees already matched (Skylar) or assigned to another unknown speaker
  const assignedNames = new Set(
    Object.values(assignments)
      .map((a) => a.displayName)
      .filter(Boolean)
  );
  const knownSpeakers = new Set(
    segments.map((s) => s.speaker).filter((s) => !s.startsWith("SPEAKER_"))
  );

  function availableAttendees(forSpeaker: string): string[] {
    const current = assignments[forSpeaker]?.displayName;
    return attendees.filter((email) => {
      const name = nameFromEmail(email);
      if (name.toLowerCase() === [...knownSpeakers][0]?.toLowerCase()) return false;
      if (assignedNames.has(name) && name !== current) return false;
      return true;
    });
  }

  function loadDemo() {
    const data = MOCK_REVIEW_DATA;
    setSegments(data.segments);
    setCentroids(data.centroids);
    setCalendarTitle(data.calendarEvent.title);
    setAttendees(data.calendarEvent.attendees);
    const initial: Record<string, Assignment> = {};
    for (const s of data.segments) {
      if (s.speaker.startsWith("SPEAKER_") && !initial[s.speaker]) {
        initial[s.speaker] = { displayName: "" };
      }
    }
    setAssignments(initial);
    setPhase("reviewing");
    setError(null);
  }

  function updateAssignment(speaker: string, field: Partial<Assignment>) {
    setAssignments((prev) => ({
      ...prev,
      [speaker]: { ...prev[speaker], ...field },
    }));
  }

  function displaySegments(): (DiarizedSegment & { display: string })[] {
    return segments.map((seg) => {
      const mapped = assignments[seg.speaker]?.displayName || seg.speaker;
      return { ...seg, display: mapped };
    });
  }

  async function handleApply() {
    setSaving(true);
    setError(null);

    // 1. Relabel segments locally
    const relabeled = segments.map((seg) => {
      const name = assignments[seg.speaker]?.displayName;
      return name ? { ...seg, speaker: name } : seg;
    });
    setSegments(relabeled);

    // 2. Enroll all assigned speakers
    const toEnroll = Object.entries(assignments).filter(
      ([, a]) => a.displayName
    );

    try {
      for (const [origLabel, assignment] of toEnroll) {
        const centroid = centroids.find((c) => c.speaker === origLabel);
        if (centroid) {
          await enrollSpeakerEmbedding(assignment.displayName, centroid.embedding, assignment.email);
        }
      }
      setAssignments({});
      setPhase("saved");
    } catch (err) {
      setError(err instanceof Error ? err.message : "Failed to save speakers");
    } finally {
      setSaving(false);
    }
  }

  // --- Idle ---
  if (phase === "idle") {
    return (
      <div className="space-y-4">
        <h2 className="text-lg font-semibold">Speaker Review</h2>
        <p className="text-sm text-gray-500">
          After a meeting, review the transcript and assign names to unknown speakers.
        </p>
        <button
          onClick={loadDemo}
          className="rounded-md bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-700"
        >
          Load Demo
        </button>
      </div>
    );
  }

  // --- Saved ---
  if (phase === "saved") {
    return (
      <div className="space-y-4">
        <h2 className="text-lg font-semibold">Speaker Review</h2>
        <div className="rounded-md bg-green-50 p-4 text-sm text-green-800">
          Speakers saved. Check the <strong>Voices</strong> tab for newly enrolled speakers.
        </div>
        {/* Show final transcript */}
        <div className="space-y-2">
          {segments.map((seg, i) => (
            <div key={i} className="flex gap-2 text-sm">
              <span className={`shrink-0 rounded px-2 py-0.5 text-xs font-medium ${colorFor(seg.speaker)}`}>
                {seg.speaker}
              </span>
              <span className="text-gray-700">{seg.text}</span>
            </div>
          ))}
        </div>
        <button
          onClick={() => {
            setPhase("idle");
            setSegments([]);
            setCentroids([]);
            setAssignments({});
          }}
          className="rounded-md bg-gray-200 px-4 py-2 text-sm font-medium text-gray-700 hover:bg-gray-300"
        >
          Reset
        </button>
      </div>
    );
  }

  // --- Reviewing ---
  const allAssigned = unknownSpeakers.every((s) => assignments[s]?.displayName);

  return (
    <div className="space-y-6">
      <h2 className="text-lg font-semibold">Speaker Review</h2>

      {/* Meeting header */}
      <div className="rounded-md bg-gray-50 px-4 py-3">
        <p className="text-sm font-medium text-gray-900">{calendarTitle}</p>
        <p className="text-xs text-gray-500">
          {attendees.length} attendees: {attendees.map(nameFromEmail).join(", ")}
        </p>
      </div>

      {/* Assignment panel */}
      <div className="space-y-4">
        <h3 className="text-sm font-semibold text-gray-700">Assign Unknown Speakers</h3>
        {unknownSpeakers.map((speaker) => {
          const assignment = assignments[speaker];
          const options = availableAttendees(speaker);
          const isCustom = assignment?.displayName && !assignment?.email;

          return (
            <div key={speaker} className="flex flex-wrap items-center gap-3 rounded-md border p-3">
              <span className={`rounded px-2 py-0.5 text-xs font-medium ${colorFor(speaker)}`}>
                {speaker}
              </span>
              <span className="text-sm text-gray-400">&rarr;</span>
              <select
                value={isCustom ? "__custom__" : assignment?.email || ""}
                onChange={(e) => {
                  const val = e.target.value;
                  if (val === "__custom__") {
                    updateAssignment(speaker, { displayName: "", email: undefined });
                  } else if (val) {
                    updateAssignment(speaker, { displayName: nameFromEmail(val), email: val });
                  } else {
                    updateAssignment(speaker, { displayName: "", email: undefined });
                  }
                }}
                className="rounded-md border px-2 py-1 text-sm"
              >
                <option value="">Select attendee...</option>
                {options.map((email) => (
                  <option key={email} value={email}>
                    {nameFromEmail(email)} ({email})
                  </option>
                ))}
                <option value="__custom__">Custom name...</option>
              </select>

              {isCustom && (
                <input
                  type="text"
                  placeholder="Enter name"
                  value={assignment?.displayName || ""}
                  onChange={(e) => updateAssignment(speaker, { displayName: e.target.value, email: undefined })}
                  className="rounded-md border px-2 py-1 text-sm"
                  autoFocus
                />
              )}
            </div>
          );
        })}
      </div>

      {/* Transcript */}
      <div className="space-y-2 rounded-md border p-4">
        {displaySegments().map((seg, i) => (
          <div key={i} className="flex gap-2 text-sm">
            <span className={`shrink-0 rounded px-2 py-0.5 text-xs font-medium ${colorFor(seg.speaker)}`}>
              {seg.display}
            </span>
            <span className="text-gray-700">{seg.text}</span>
          </div>
        ))}
      </div>

      {error && (
        <p className="text-sm text-red-600">{error}</p>
      )}

      <div className="flex gap-3">
        <button
          onClick={handleApply}
          disabled={!allAssigned || saving}
          className="rounded-md bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-700 disabled:opacity-50"
        >
          {saving ? "Saving..." : "Apply"}
        </button>
        <button
          onClick={() => {
            setPhase("idle");
            setSegments([]);
            setCentroids([]);
            setAssignments({});
          }}
          className="rounded-md bg-gray-200 px-4 py-2 text-sm font-medium text-gray-700 hover:bg-gray-300"
        >
          Cancel
        </button>
      </div>
    </div>
  );
}
