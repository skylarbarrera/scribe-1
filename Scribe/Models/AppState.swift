import Foundation
import SwiftUI

@Observable
final class AppState {
    // Server
    var serverOnline = false

    // Recording
    var recording = false
    var recordingTitle = ""
    var recordingElapsed: TimeInterval = 0
    var recordingStartDate: Date?
    var transcribing = false
    var summarizing = false
    var summarizationAvailable = false

    // Calendar / OAuth
    var calendarConnected = false
    var calendarEmail: String?
    var profileName: String?
    var profilePicture: String?
    var profileImage: NSImage?

    // Speakers
    var speakers: [Speaker] = []
    var speakersFetched = false

    // Meetings
    var meetings: [Meeting] = []
    var meetingsFetched = false

    // Account
    var accountFetched = false

    // Onboarding
    var hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")

    // Settings
    @ObservationIgnored
    @AppStorage("savePath") var savePath: String = NSHomeDirectory() + "/Documents/Scribe"

    // Callbacks
    var onRecordingChanged: ((Bool) -> Void)?
    var onTrayStateChanged: (() -> Void)?

    // Polling
    private var healthTimer: Timer?
    private var recordingTimer: Timer?
    private var stoppingRecording = false

    /// Whether a given speaker email matches the signed-in user.
    func isCurrentUser(email: String?) -> Bool {
        guard let userEmail = calendarEmail, let speakerEmail = email else { return false }
        return userEmail.lowercased() == speakerEmail.lowercased()
    }

    /// Returns the profile image for a speaker name, if available.
    func avatarImage(for speakerName: String) -> NSImage? {
        // Match current user by profile name.
        if let name = profileName, !name.isEmpty, speakerName == name {
            return profileImage
        }
        return nil
    }

    init() {
        loadMeetings()
        meetingsFetched = true
        startHealthPolling()
        // Eagerly load calendar profile + speakers on launch.
        Task {
            await refreshCalendarStatus()
            accountFetched = true
            await refreshSpeakers()
        }
    }

    deinit {
        healthTimer?.invalidate()
        recordingTimer?.invalidate()
    }

    // MARK: - Health Polling

    func startHealthPolling() {
        // Fire immediately, then every 3s.
        Task { await pollHealth() }
        healthTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { await self?.pollHealth() }
        }
    }

    @MainActor
    private func pollHealth() async {
        do {
            let health = try await ScribeAPI.shared.getHealth()
            serverOnline = true
            summarizationAvailable = health.capabilities?.summarization ?? false
            let wasRecording = recording
            recording = health.recording

            // If we were recording and now we're not, the recording ended
            // externally. Skip if we're already handling a user-initiated stop.
            if wasRecording && !recording && recordingStartDate != nil && !stoppingRecording {
                handleRecordingStopped(wavPath: nil)
            }

            if wasRecording != recording {
                onRecordingChanged?(recording)
            }
        } catch {
            serverOnline = false
            recording = false
        }
    }

    // MARK: - Recording

    @MainActor
    func startRecording(title: String = "Untitled Recording") async {
        do {
            _ = try await ScribeAPI.shared.startRecording(title: title)
            recording = true
            recordingTitle = title
            recordingElapsed = 0
            recordingStartDate = Date()
            onRecordingChanged?(true)
            startRecordingTimer()
        } catch {
            // Error handled silently — server offline state will reflect.
        }
    }

    @MainActor
    func stopRecording() async {
        stoppingRecording = true
        defer { stoppingRecording = false }

        var wavPath: String?
        var serverDuration: Double?
        var calendarEvent: CalendarEventInfo?
        var ranOverInto: String?

        do {
            let result = try await ScribeAPI.shared.stopRecording()
            wavPath = result.wavPath
            serverDuration = result.durationSec
            calendarEvent = result.calendarEvent
            ranOverInto = result.ranOverInto
        } catch {
            // 409 = already stopped, still create the meeting.
        }

        recording = false
        onRecordingChanged?(false)
        stopRecordingTimer()
        handleRecordingStopped(
            wavPath: wavPath,
            serverDuration: serverDuration,
            calendarEvent: calendarEvent,
            ranOverInto: ranOverInto
        )
    }

    /// Shared logic for creating a meeting when recording ends, regardless of how it stopped.
    @MainActor
    private func handleRecordingStopped(
        wavPath: String?,
        serverDuration: Double? = nil,
        calendarEvent: CalendarEventInfo? = nil,
        ranOverInto: String? = nil
    ) {
        let title = calendarEvent?.title
            ?? (recordingTitle.isEmpty ? "Untitled Recording" : recordingTitle)
        let startDate = recordingStartDate ?? Date()
        let duration = serverDuration ?? recordingElapsed

        // Guard against creating duplicate meetings (health poll + explicit stop race).
        guard recordingStartDate != nil else { return }
        recordingStartDate = nil

        // Current user is always the first speaker.
        var initialSpeakers: [String] = []
        if let name = profileName, !name.isEmpty {
            initialSpeakers.append(name)
        }

        let meeting = Meeting(
            title: title,
            date: startDate,
            duration: duration,
            speakers: initialSpeakers,
            filePath: wavPath,
            ranOverInto: ranOverInto
        )
        meetings.insert(meeting, at: 0)
        saveMeetings()

        guard let wavPath else {
            // No audio file — nothing to transcribe.
            return
        }

        let meetingID = meeting.id
        let attendeeEmails = calendarEvent?.attendees
        transcribing = true
        onTrayStateChanged?()

        Task {
            await self.runTranscription(wavPath: wavPath, meetingID: meetingID, attendeeEmails: attendeeEmails)
        }
    }

    @MainActor
    private func runTranscription(wavPath: String, meetingID: UUID, attendeeEmails: [String]? = nil) async {
        defer {
            transcribing = false
            onTrayStateChanged?()
        }

        do {
            let result = try await ScribeAPI.shared.transcribeDiarize(wavPath: wavPath, attendeeEmails: attendeeEmails)

            guard let idx = meetings.firstIndex(where: { $0.id == meetingID }) else { return }

            // Map server segments to model segments.
            meetings[idx].segments = result.segments.map { seg in
                Meeting.TranscriptSegment(
                    speaker: seg.speaker,
                    text: seg.text,
                    start: seg.start,
                    end: seg.end
                )
            }

            // Merge speakers: keep current user first, add any new ones from transcription.
            let existing = Set(meetings[idx].speakers)
            let newSpeakers = result.speakers.filter { !existing.contains($0) }
            meetings[idx].speakers.append(contentsOf: newSpeakers)

            // Flag if any unknown speakers remain.
            meetings[idx].hasUnknownSpeakers = meetings[idx].speakers.contains { $0.hasPrefix("SPEAKER_") }

            saveMeetings()

            // Summarize if the server supports it.
            if summarizationAvailable {
                summarizing = true
                do {
                    let summaryResult = try await ScribeAPI.shared.summarizeMeeting(
                        segments: meetings[idx].segments
                    )
                    meetings[idx].summary = summaryResult.summary
                    meetings[idx].actionItems = summaryResult.actionItems.isEmpty
                        ? nil : summaryResult.actionItems
                    saveMeetings()
                } catch {
                    // Summarization failed — meeting saved without summary.
                }
                summarizing = false
            }
        } catch {
            // Transcription failed — meeting stays with empty segments.
        }
    }

    private func startRecordingTimer() {
        recordingElapsed = 0
        // Schedule on RunLoop.main so SwiftUI picks up changes immediately.
        recordingTimer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, let start = self.recordingStartDate else { return }
            self.recordingElapsed = Date().timeIntervalSince(start)
        }
        RunLoop.main.add(recordingTimer!, forMode: .common)
    }

    private func stopRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
    }

    // MARK: - Speakers

    @MainActor
    func refreshSpeakers() async {
        do {
            speakers = try await ScribeAPI.shared.listSpeakers()
        } catch {
            // Keep existing list on error.
        }
        speakersFetched = true
    }

    @MainActor
    func deleteSpeaker(name: String) async {
        do {
            try await ScribeAPI.shared.deleteSpeaker(name: name)
            speakers.removeAll { $0.name == name }
        } catch {
            // Keep existing list on error.
        }
    }

    // MARK: - Meeting Persistence

    private var meetingsFileURL: URL {
        URL(fileURLWithPath: savePath).appendingPathComponent("meetings.json")
    }

    func saveMeetings() {
        do {
            let dir = URL(fileURLWithPath: savePath)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(meetings)
            try data.write(to: meetingsFileURL, options: .atomic)
        } catch {
            // Save failed silently — data stays in memory.
        }
    }

    private func loadMeetings() {
        let url = meetingsFileURL
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            meetings = try decoder.decode([Meeting].self, from: data)
        } catch {
            // Load failed — start fresh.
        }
    }

    func generateTranscriptMarkdown(for meeting: Meeting) -> String {
        var md = "# \(meeting.title)\n\n"
        md += "**Date:** \(meeting.date.formatted(date: .abbreviated, time: .shortened))\n\n"

        if let summary = meeting.summary {
            md += "## Summary\n\n\(summary)\n\n"
        }

        if let items = meeting.actionItems, !items.isEmpty {
            md += "## Action Items\n\n"
            for item in items {
                md += "- \(item)\n"
            }
            md += "\n"
        }

        if !meeting.segments.isEmpty {
            md += "## Transcript\n\n"
            for segment in meeting.segments {
                let m = Int(segment.start) / 60
                let s = Int(segment.start) % 60
                let ts = String(format: "%d:%02d", m, s)
                md += "**\(segment.speaker)** (\(ts)): \(segment.text)\n\n"
            }
        }

        return md
    }

    // MARK: - Calendar

    @MainActor
    func refreshCalendarStatus() async {
        do {
            let status = try await ScribeAPI.shared.getCalendarStatus()
            calendarConnected = status.connected
            calendarEmail = status.email
            if calendarConnected {
                await refreshProfile()
            }
        } catch {
            calendarConnected = false
        }
    }

    @MainActor
    func refreshProfile() async {
        do {
            let profile = try await ScribeAPI.shared.getCalendarProfile()
            profileName = profile.name.isEmpty ? nil : profile.name
            profilePicture = profile.picture
            calendarEmail = profile.email.isEmpty ? calendarEmail : profile.email
            // Fetch the actual image data (AsyncImage is unreliable outside sandbox).
            await loadProfileImage()
        } catch {
            // Keep existing profile on error.
        }
    }

    @MainActor
    private func loadProfileImage() async {
        guard let urlString = profilePicture, let url = URL(string: urlString) else {
            profileImage = nil
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            profileImage = NSImage(data: data)
        } catch {
            profileImage = nil
        }
    }

    @MainActor
    func startOAuthFlow() async {
        do {
            let authResponse = try await ScribeAPI.shared.getCalendarAuthURL()
            if let url = URL(string: authResponse.url) {
                NSWorkspace.shared.open(url)
                // Poll for connection.
                await pollForConnection()
            }
        } catch {
            // Failed to get auth URL.
        }
    }

    @MainActor
    func disconnectCalendar() async {
        do {
            try await ScribeAPI.shared.disconnectCalendar()
            calendarConnected = false
            calendarEmail = nil
            profileName = nil
            profilePicture = nil
            profileImage = nil
        } catch {
            // Error handled silently.
        }
    }

    @MainActor
    private func pollForConnection() async {
        for _ in 0..<60 {
            try? await Task.sleep(for: .seconds(2))
            let status = try? await ScribeAPI.shared.getCalendarStatus()
            if status?.connected == true {
                calendarConnected = true
                calendarEmail = status?.email
                await refreshProfile()
                return
            }
        }
    }
}
