import { useState } from "react";
import { MOCK_MEETINGS } from "../lib/mock-meetings";
import { MOCK_REVIEW_DATA } from "../lib/mock-review-data";
import type { Meeting } from "../lib/types";
import { MeetingDetail } from "./MeetingDetail";
import {
  ActionButton,
  Avatar,
  InnerPanel,
  ListItem,
  SectionTitle,
} from "./atoms";

function ChevronRight() {
  return (
    <svg
      width="14"
      height="14"
      viewBox="0 0 14 14"
      fill="none"
      className="shrink-0 text-text-tertiary"
    >
      <path
        d="M5.25 3.5L8.75 7L5.25 10.5"
        stroke="currentColor"
        strokeWidth="1.5"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}

export function MeetingsTab() {
  const [selectedMeeting, setSelectedMeeting] = useState<Meeting | null>(null);

  // Show detail view
  if (selectedMeeting) {
    // Product Sync (id=1) has mock transcript data
    const hasTranscript = selectedMeeting.id === "1";
    return (
      <MeetingDetail
        meeting={selectedMeeting}
        segments={hasTranscript ? MOCK_REVIEW_DATA.segments : []}
        centroids={hasTranscript ? MOCK_REVIEW_DATA.centroids : []}
        attendees={hasTranscript ? MOCK_REVIEW_DATA.calendarEvent.attendees : []}
        onBack={() => setSelectedMeeting(null)}
        onSaved={() => {
          // Could refresh data here
        }}
      />
    );
  }

  const activeMeeting = MOCK_MEETINGS.find((m) => m.unknownCount);
  const recentMeetings = MOCK_MEETINGS.filter((m) => !m.unknownCount);

  return (
    <div className="space-y-4">
      {/* Active meeting with unknowns */}
      {activeMeeting && (
        <InnerPanel variant="callout" className="p-3 space-y-2.5">
          <div className="flex items-start justify-between">
            <div>
              <div className="text-[13px] font-medium text-text-primary">
                {activeMeeting.title}
              </div>
              <div className="text-[11px] text-text-secondary">
                {activeMeeting.time} · {activeMeeting.duration}
              </div>
            </div>
            <div className="flex -space-x-1.5">
              {activeMeeting.speakers.map((name) => (
                <Avatar key={name} name={name} size="sm" />
              ))}
            </div>
          </div>
          <div className="flex items-center justify-between">
            <span className="text-[12px] text-accent">
              {activeMeeting.unknownCount} unknown speaker
              {(activeMeeting.unknownCount ?? 0) > 1 ? "s" : ""}
            </span>
            <ActionButton
              variant="primary"
              size="sm"
              onClick={() => setSelectedMeeting(activeMeeting)}
            >
              Assign
            </ActionButton>
          </div>
        </InnerPanel>
      )}

      {/* Recent meetings */}
      <div className="space-y-2">
        <SectionTitle>Recent</SectionTitle>
        <InnerPanel className="divide-y divide-border-subtle overflow-hidden">
          {recentMeetings.map((meeting) => (
            <ListItem
              key={meeting.id}
              leading={
                <div className="flex -space-x-1">
                  {meeting.speakers.slice(0, 2).map((name) => (
                    <Avatar key={name} name={name} size="sm" />
                  ))}
                </div>
              }
              title={meeting.title}
              subtitle={`${meeting.time} · ${meeting.duration} · ${meeting.speakers.length} speakers`}
              trailing={<ChevronRight />}
              onClick={() => setSelectedMeeting(meeting)}
            />
          ))}
        </InnerPanel>
      </div>
    </div>
  );
}
