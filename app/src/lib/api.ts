import type {
  CalendarAuthUrl,
  CalendarDisconnectResponse,
  CalendarStatus,
  HealthResponse,
  RecordStartRequest,
  RecordStartResponse,
  RecordStopResponse,
  RecordStatusResponse,
  SpeakerListResponse,
  SpeakerEnrollResponse,
  SpeakerDeleteResponse,
} from "./types";

const BASE = "http://127.0.0.1:7331";

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const res = await fetch(`${BASE}${path}`, init);
  if (!res.ok) {
    const body = await res.json().catch(() => ({ error: res.statusText }));
    throw new Error(body.error ?? res.statusText);
  }
  return res.json();
}

export async function getHealth(): Promise<HealthResponse> {
  return request("/health");
}

export async function getRecordStatus(): Promise<RecordStatusResponse> {
  return request("/record/status");
}

export async function startRecording(
  body?: RecordStartRequest
): Promise<RecordStartResponse> {
  return request("/record/start", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body ?? {}),
  });
}

export async function stopRecording(): Promise<RecordStopResponse> {
  return request("/record/stop", { method: "POST" });
}

export async function getSpeakers(): Promise<SpeakerListResponse> {
  return request("/speakers");
}

export async function enrollSpeaker(
  name: string,
  audioBlob: Blob
): Promise<SpeakerEnrollResponse> {
  const form = new FormData();
  form.append("audio", audioBlob, "enrollment.webm");
  form.append("metadata", JSON.stringify({ name }));
  const res = await fetch(`${BASE}/speakers`, { method: "POST", body: form });
  if (!res.ok) {
    const body = await res.json().catch(() => ({ error: res.statusText }));
    throw new Error(body.error ?? res.statusText);
  }
  return res.json();
}

export async function deleteSpeaker(
  name: string
): Promise<SpeakerDeleteResponse> {
  return request(`/speakers/${encodeURIComponent(name)}`, {
    method: "DELETE",
  });
}

export async function getCalendarAuthUrl(): Promise<CalendarAuthUrl> {
  return request("/calendar/auth-url");
}

export async function getCalendarStatus(): Promise<CalendarStatus> {
  return request("/calendar/status");
}

export async function disconnectCalendar(): Promise<CalendarDisconnectResponse> {
  return request("/calendar/disconnect", { method: "POST" });
}

export async function enrollSpeakerEmbedding(
  name: string,
  embedding: number[],
  email?: string
): Promise<SpeakerEnrollResponse> {
  return request("/speakers/enroll-embedding", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ name, embedding, ...(email && { email }) }),
  });
}
