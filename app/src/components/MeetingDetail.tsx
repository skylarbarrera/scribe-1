import { useCallback, useState } from "react";
import { enrollSpeakerEmbedding } from "../lib/api";
import type { Meeting, DiarizedSegment, SpeakerCentroid } from "../lib/types";
import {
  ActionButton,
  Avatar,
  Dropdown,
  InnerPanel,
  SectionTitle,
} from "./atoms";

function nameFromEmail(email: string): string {
  const local = email.split("@")[0];
  return local.charAt(0).toUpperCase() + local.slice(1);
}

interface MeetingDetailProps {
  meeting: Meeting;
  segments: DiarizedSegment[];
  centroids: SpeakerCentroid[];
  attendees: string[];
  onBack: () => void;
  onSaved?: () => void;
}

export function MeetingDetail({
  meeting,
  segments,
  centroids,
  attendees,
  onBack,
  onSaved,
}: MeetingDetailProps) {
  const [assignments, setAssignments] = useState<
    Record<string, { displayName: string; email?: string }>
  >(() => {
    const init: Record<string, { displayName: string; email?: string }> = {};
    for (const seg of segments) {
      if (seg.speaker.startsWith("SPEAKER_") && !init[seg.speaker]) {
        init[seg.speaker] = { displayName: "" };
      }
    }
    return init;
  });
  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const unknownSpeakers = [
    ...new Set(
      segments.map((s) => s.speaker).filter((s) => s.startsWith("SPEAKER_"))
    ),
  ];

  const knownSpeakers = new Set(
    segments.map((s) => s.speaker).filter((s) => !s.startsWith("SPEAKER_"))
  );

  const assignedNames = new Set(
    Object.values(assignments)
      .map((a) => a.displayName)
      .filter(Boolean)
  );

  function availableAttendees(forSpeaker: string): { value: string; label: string; subtitle: string }[] {
    const current = assignments[forSpeaker]?.displayName;
    return attendees
      .filter((email) => {
        const name = nameFromEmail(email);
        if ([...knownSpeakers].some((k) => k.toLowerCase() === name.toLowerCase()))
          return false;
        if (assignedNames.has(name) && name !== current) return false;
        return true;
      })
      .map((email) => ({
        value: email,
        label: nameFromEmail(email),
        subtitle: email,
      }));
  }

  const handleSave = useCallback(async () => {
    setSaving(true);
    setError(null);
    try {
      for (const [origLabel, assignment] of Object.entries(assignments)) {
        if (!assignment.displayName) continue;
        const centroid = centroids.find((c) => c.speaker === origLabel);
        if (centroid) {
          await enrollSpeakerEmbedding(
            assignment.displayName,
            centroid.embedding,
            assignment.email
          );
        }
      }
      setSaved(true);
      onSaved?.();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Failed to save");
    } finally {
      setSaving(false);
    }
  }, [assignments, centroids, onSaved]);

  const allAssigned = unknownSpeakers.every((s) => assignments[s]?.displayName);

  return (
    <div className="space-y-4">
      {/* Back + title */}
      <button
        onClick={onBack}
        className="flex items-center gap-1 text-[12px] text-accent hover:text-accent-hover transition-colors"
      >
        <svg width="14" height="14" viewBox="0 0 14 14" fill="none">
          <path
            d="M8.75 10.5L5.25 7L8.75 3.5"
            stroke="currentColor"
            strokeWidth="1.5"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </svg>
        Meetings
      </button>

      {/* Meeting header */}
      <div>
        <div className="text-[15px] font-semibold text-text-primary">
          {meeting.title}
        </div>
        <div className="text-[12px] text-text-secondary">
          {meeting.time} · {meeting.duration}
        </div>
      </div>

      {/* Speakers */}
      <div className="flex gap-2">
        {meeting.speakers.map((name) => (
          <div key={name} className="flex items-center gap-1.5">
            <Avatar name={name} size="sm" />
            <span className="text-[12px] text-text-secondary">{name}</span>
          </div>
        ))}
      </div>

      {/* Unknown speaker assignment */}
      {unknownSpeakers.length > 0 && !saved && (
        <div className="space-y-2">
          <SectionTitle>Assign Unknown Speakers</SectionTitle>
          <InnerPanel variant="callout" className="p-3 space-y-3">
            {unknownSpeakers.map((speaker) => {
              const assignment = assignments[speaker];
              const options = availableAttendees(speaker);

              return (
                <div key={speaker} className="space-y-1.5">
                  <div className="text-[12px] text-text-secondary">
                    {speaker}
                  </div>
                  <Dropdown
                    placeholder="Select attendee..."
                    options={options}
                    value={assignment?.email || ""}
                    onChange={(val) => {
                      if (val) {
                        setAssignments((prev) => ({
                          ...prev,
                          [speaker]: {
                            displayName: nameFromEmail(val),
                            email: val,
                          },
                        }));
                      } else {
                        setAssignments((prev) => ({
                          ...prev,
                          [speaker]: { displayName: "" },
                        }));
                      }
                    }}
                  />
                </div>
              );
            })}

            {error && (
              <p className="text-[12px] text-destructive">{error}</p>
            )}

            <ActionButton
              variant="primary"
              size="full"
              disabled={!allAssigned || saving}
              onClick={handleSave}
            >
              {saving ? "Saving..." : "Save Assignments"}
            </ActionButton>
          </InnerPanel>
        </div>
      )}

      {saved && (
        <InnerPanel className="p-3">
          <p className="text-[12px] text-status-green">
            Speakers assigned and enrolled.
          </p>
        </InnerPanel>
      )}

      {/* Transcript */}
      {segments.length > 0 && (
        <div className="space-y-2">
          <SectionTitle>Transcript</SectionTitle>
          <InnerPanel className="p-3 space-y-2">
            {segments.map((seg, i) => {
              const displayName =
                (!saved && assignments[seg.speaker]?.displayName) ||
                seg.speaker;
              return (
                <div key={i} className="flex gap-2 text-[12px]">
                  <span className="shrink-0 font-medium text-accent">
                    {displayName}
                  </span>
                  <span className="text-text-secondary">{seg.text}</span>
                </div>
              );
            })}
          </InnerPanel>
        </div>
      )}

      {/* Empty state for meetings without transcript */}
      {segments.length === 0 && (
        <div className="space-y-2">
          <SectionTitle>Transcript</SectionTitle>
          <InnerPanel className="p-6 text-center">
            <p className="text-[12px] text-text-tertiary">
              No transcript available for this meeting.
            </p>
          </InnerPanel>
        </div>
      )}
    </div>
  );
}
