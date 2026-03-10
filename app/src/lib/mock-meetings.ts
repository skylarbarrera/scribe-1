import type { Meeting } from "./types";

export const MOCK_MEETINGS: Meeting[] = [
  {
    id: "1",
    title: "Product Sync",
    time: "Now",
    duration: "32 min",
    speakers: ["Skylar", "Jordan"],
    unknownCount: 2,
  },
  {
    id: "2",
    title: "Q3 Planning Session",
    time: "Yesterday",
    duration: "58 min",
    speakers: ["Skylar", "Jordan", "Morgan"],
  },
  {
    id: "3",
    title: "Design Review: iOS App",
    time: "Yesterday",
    duration: "45 min",
    speakers: ["Skylar", "Alex"],
  },
  {
    id: "4",
    title: "1:1 with Sarah",
    time: "Mon",
    duration: "30 min",
    speakers: ["Skylar", "Sarah"],
  },
  {
    id: "5",
    title: "Engineering Standup",
    time: "Mon",
    duration: "15 min",
    speakers: ["Skylar", "Jordan", "Morgan", "Alex"],
  },
];
