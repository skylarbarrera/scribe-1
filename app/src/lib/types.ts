/** Mirrors server/types.py */

export interface HealthResponse {
  status: string;
  models_loaded: boolean;
  recording: boolean;
  uptime_sec: number;
}

export interface RecordStartRequest {
  title?: string;
}

export interface RecordStartResponse {
  status: string;
  title: string;
}

export interface RecordStopResponse {
  status: string;
  wav_path: string;
  duration_sec: number;
}

export interface RecordStatusResponse {
  recording: boolean;
  title: string;
  elapsed_sec: number;
}

export interface ErrorResponse {
  error: string;
}

export interface Speaker {
  name: string;
  role?: string;
}

export interface Meeting {
  id: string;
  title: string;
  time: string;
  duration: string;
  speakers: string[];
  unknownCount?: number;
}

export interface SpeakerEnrollResponse {
  name: string;
  status: string;
}

export interface SpeakerDeleteResponse {
  status: string;
}

export interface SpeakerListResponse {
  speakers: Speaker[];
}

export interface CalendarStatus {
  connected: boolean;
  email: string | null;
}

export interface CalendarAuthUrl {
  url: string;
}

export interface CalendarDisconnectResponse {
  status: string;
}

export interface DiarizedSegment {
  speaker: string;
  text: string;
  start: number;
  end: number;
}

export interface SpeakerCentroid {
  speaker: string;
  embedding: number[];
}

export interface CalendarEvent {
  title: string;
  attendees: string[];
}

export interface ReviewData {
  segments: DiarizedSegment[];
  centroids: SpeakerCentroid[];
  calendarEvent: CalendarEvent;
}
