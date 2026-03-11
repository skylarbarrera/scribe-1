import Foundation

// MARK: - API Error

enum ScribeAPIError: LocalizedError {
    case serverUnreachable
    case badStatus(Int, String)
    case decodingFailed(Error)
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .serverUnreachable: "Server is not reachable"
        case .badStatus(let code, let msg): "Server error \(code): \(msg)"
        case .decodingFailed(let err): "Decoding failed: \(err.localizedDescription)"
        case .invalidURL: "Invalid URL"
        }
    }
}

// MARK: - Response Types

struct HealthCapabilities: Codable {
    let summarization: Bool
}

struct HealthResponse: Codable {
    let status: String
    let recording: Bool
    let uptimeSec: Int
    let capabilities: HealthCapabilities?

    enum CodingKeys: String, CodingKey {
        case status, recording, capabilities
        case uptimeSec = "uptime_sec"
    }
}

struct RecordStartResponse: Codable {
    let status: String
    let title: String
}

struct CalendarEventInfo: Codable {
    let title: String
    let attendees: [String]
}

struct RecordStopResponse: Codable {
    let status: String
    let wavPath: String
    let durationSec: Double
    let calendarEvent: CalendarEventInfo?
    let ranOverInto: String?

    enum CodingKeys: String, CodingKey {
        case status
        case wavPath = "wav_path"
        case durationSec = "duration_sec"
        case calendarEvent = "calendar_event"
        case ranOverInto = "ran_over_into"
    }
}

struct RecordStatusResponse: Codable {
    let recording: Bool
    let title: String?
    let elapsedSec: Double?

    enum CodingKeys: String, CodingKey {
        case recording
        case title
        case elapsedSec = "elapsed_sec"
    }
}

struct CalendarAuthURLResponse: Codable {
    let url: String
}

struct CalendarStatusResponse: Codable {
    let connected: Bool
    let email: String?
}

struct CalendarProfileResponse: Codable {
    let name: String
    let email: String
    let picture: String?
}

struct ErrorResponseBody: Codable {
    let error: String
}

struct EnrollResponse: Codable {
    let name: String
    let status: String
}

struct SummarizeResponse: Codable {
    let summary: String
    let actionItems: [String]

    enum CodingKeys: String, CodingKey {
        case summary
        case actionItems = "action_items"
    }
}

struct TranscribeDiarizeResponse: Codable {
    let segments: [TranscriptSegmentResponse]
    let speakers: [String]

    struct TranscriptSegmentResponse: Codable {
        let speaker: String
        let text: String
        let start: Double
        let end: Double
    }
}

// MARK: - API Client

actor ScribeAPI {
    static let shared = ScribeAPI()

    private let baseURL = "http://127.0.0.1:7331"
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        session = URLSession(configuration: config)
    }

    // MARK: - Health

    func getHealth() async throws -> HealthResponse {
        try await get("/health")
    }

    // MARK: - Recording

    func startRecording(title: String = "Untitled Recording") async throws -> RecordStartResponse {
        try await postJSON("/record/start", body: ["title": title])
    }

    func stopRecording() async throws -> RecordStopResponse {
        try await postJSON("/record/stop", body: [:] as [String: String])
    }

    func getRecordStatus() async throws -> RecordStatusResponse {
        try await get("/record/status")
    }

    // MARK: - Transcription

    func transcribeDiarize(wavPath: String, attendeeEmails: [String]? = nil) async throws -> TranscribeDiarizeResponse {
        let audioData = try Data(contentsOf: URL(fileURLWithPath: wavPath))
        let boundary = UUID().uuidString
        var body = Data()

        // Audio part
        body.appendMultipart(boundary: boundary, name: "audio", filename: "recording.wav", mimeType: "audio/wav", data: audioData)
        // Metadata part (attendee emails for scoped speaker matching)
        if let emails = attendeeEmails, !emails.isEmpty {
            let metadata = ["attendee_emails": emails]
            let metadataJSON = try JSONSerialization.data(withJSONObject: metadata)
            body.appendMultipart(boundary: boundary, name: "metadata", filename: nil, mimeType: "application/json", data: metadataJSON)
        }
        // Close boundary
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        // Transcription can take a while — use a longer timeout.
        guard let url = URL(string: baseURL + "/transcribe-diarize") else { throw ScribeAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        request.timeoutInterval = 300  // 5 minutes for long recordings

        let (data, response) = try await session.data(for: request)
        try validateResponse(response, data: data)
        return try decode(data)
    }

    // MARK: - Summarization

    func summarizeMeeting(segments: [Meeting.TranscriptSegment]) async throws -> SummarizeResponse {
        let payload = segments.map { seg -> [String: Any] in
            [
                "speaker": seg.speaker,
                "text": seg.text,
                "start": seg.start,
                "end": seg.end,
            ]
        }
        let body = try JSONSerialization.data(withJSONObject: ["segments": payload])
        return try await postRawJSON("/summarize", body: body)
    }

    // MARK: - Speakers

    func listSpeakers() async throws -> [Speaker] {
        let response: SpeakersResponse = try await get("/speakers")
        return response.speakers
    }

    func enrollSpeaker(name: String, audioData: Data, filename: String = "enrollment.wav") async throws -> EnrollResponse {
        let metadata = ["name": name]
        let metadataJSON = try JSONSerialization.data(withJSONObject: metadata)

        var body = Data()
        let boundary = UUID().uuidString

        // Audio part
        body.appendMultipart(boundary: boundary, name: "audio", filename: filename, mimeType: "audio/wav", data: audioData)
        // Metadata part
        body.appendMultipart(boundary: boundary, name: "metadata", filename: nil, mimeType: "application/json", data: metadataJSON)
        // Close boundary
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        return try await postMultipart("/speakers", boundary: boundary, body: body)
    }

    func enrollEmbedding(name: String, embedding: [Double], email: String? = nil) async throws -> EnrollResponse {
        var payload: [String: Any] = ["name": name, "embedding": embedding]
        if let email { payload["email"] = email }
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await postRawJSON("/speakers/enroll-embedding", body: body)
    }

    func deleteSpeaker(name: String) async throws {
        guard let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw ScribeAPIError.invalidURL
        }
        let _: [String: String] = try await delete("/speakers/\(encoded)")
    }

    // MARK: - Calendar / OAuth

    func getCalendarAuthURL() async throws -> CalendarAuthURLResponse {
        try await get("/calendar/auth-url")
    }

    func getCalendarStatus() async throws -> CalendarStatusResponse {
        try await get("/calendar/status")
    }

    func getCalendarProfile() async throws -> CalendarProfileResponse {
        try await get("/calendar/profile")
    }

    func disconnectCalendar() async throws {
        let _: [String: String] = try await postJSON("/calendar/disconnect", body: [:] as [String: String])
    }

    // MARK: - Generic Requests

    private func get<T: Decodable>(_ path: String) async throws -> T {
        guard let url = URL(string: baseURL + path) else { throw ScribeAPIError.invalidURL }
        let (data, response) = try await session.data(from: url)
        try validateResponse(response, data: data)
        return try decode(data)
    }

    private func postJSON<T: Decodable, B: Encodable>(_ path: String, body: B) async throws -> T {
        guard let url = URL(string: baseURL + path) else { throw ScribeAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await session.data(for: request)
        try validateResponse(response, data: data)
        return try decode(data)
    }

    private func postRawJSON<T: Decodable>(_ path: String, body: Data) async throws -> T {
        guard let url = URL(string: baseURL + path) else { throw ScribeAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        let (data, response) = try await session.data(for: request)
        try validateResponse(response, data: data)
        return try decode(data)
    }

    private func postMultipart<T: Decodable>(_ path: String, boundary: String, body: Data) async throws -> T {
        guard let url = URL(string: baseURL + path) else { throw ScribeAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        let (data, response) = try await session.data(for: request)
        try validateResponse(response, data: data)
        return try decode(data)
    }

    private func delete<T: Decodable>(_ path: String) async throws -> T {
        guard let url = URL(string: baseURL + path) else { throw ScribeAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        let (data, response) = try await session.data(for: request)
        try validateResponse(response, data: data)
        return try decode(data)
    }

    // MARK: - Helpers

    private func validateResponse(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw ScribeAPIError.serverUnreachable
        }
        guard (200...299).contains(http.statusCode) else {
            let msg = (try? JSONDecoder().decode(ErrorResponseBody.self, from: data))?.error ?? "Unknown error"
            throw ScribeAPIError.badStatus(http.statusCode, msg)
        }
    }

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw ScribeAPIError.decodingFailed(error)
        }
    }
}

// MARK: - Data Multipart Helper

extension Data {
    mutating func appendMultipart(boundary: String, name: String, filename: String?, mimeType: String, data: Data) {
        var header = "--\(boundary)\r\n"
        header += "Content-Disposition: form-data; name=\"\(name)\""
        if let filename {
            header += "; filename=\"\(filename)\""
        }
        header += "\r\n"
        header += "Content-Type: \(mimeType)\r\n\r\n"
        append(header.data(using: .utf8)!)
        append(data)
        append("\r\n".data(using: .utf8)!)
    }
}
