import type { ReviewData } from "./types";

/**
 * Mock diarization output for a 3-person "Weekly Standup" meeting.
 * Skylar was auto-matched via enrolled voice; two speakers remain unknown.
 * Embeddings are fake 192-dim vectors (matching the real model dimension).
 */

const fakeCentroid = (seed: number): number[] =>
  Array.from({ length: 192 }, (_, i) => Math.sin(seed * (i + 1) * 0.1));

export const MOCK_REVIEW_DATA: ReviewData = {
  segments: [
    { speaker: "Skylar", text: "Hey everyone, let's get started. Quick standup — what's everyone working on?", start: 0.0, end: 4.2 },
    { speaker: "SPEAKER_01", text: "Morning! I'm wrapping up the auth migration. Should be done by EOD.", start: 4.5, end: 8.1 },
    { speaker: "SPEAKER_02", text: "I'm on the dashboard redesign. Got the new layout merged yesterday, now doing polish.", start: 8.4, end: 13.0 },
    { speaker: "Skylar", text: "Nice. Any blockers?", start: 13.3, end: 14.5 },
    { speaker: "SPEAKER_01", text: "Yeah, I need the new API keys from DevOps. Pinged them yesterday but no response yet.", start: 14.8, end: 19.2 },
    { speaker: "Skylar", text: "I'll follow up with them after this. Morgan, anything blocking you?", start: 19.5, end: 22.8 },
    { speaker: "SPEAKER_02", text: "Nope, all clear on my end. Might need a design review later today though.", start: 23.0, end: 27.1 },
    { speaker: "Skylar", text: "Sounds good. I'll ping you after lunch for that. Alright, let's wrap up — good sync everyone.", start: 27.4, end: 32.5 },
    { speaker: "SPEAKER_01", text: "Thanks! Talk later.", start: 32.8, end: 34.0 },
    { speaker: "SPEAKER_02", text: "See ya!", start: 34.2, end: 35.0 },
  ],
  centroids: [
    { speaker: "Skylar", embedding: fakeCentroid(1) },
    { speaker: "SPEAKER_01", embedding: fakeCentroid(2) },
    { speaker: "SPEAKER_02", embedding: fakeCentroid(3) },
  ],
  calendarEvent: {
    title: "Weekly Standup",
    attendees: [
      "skylar@company.com",
      "jordan@company.com",
      "morgan@company.com",
    ],
  },
};
