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

    // Calendar / OAuth
    var calendarConnected = false
    var calendarEmail: String?
    var profileName: String?
    var profilePicture: String?

    // Speakers
    var speakers: [Speaker] = []

    // Meetings (mock for now)
    var meetings: [Meeting] = Meeting.mockMeetings

    // Settings
    @ObservationIgnored
    @AppStorage("savePath") var savePath: String = NSHomeDirectory() + "/Documents/Scribe"

    // Callbacks
    var onRecordingChanged: ((Bool) -> Void)?

    // Polling
    private var healthTimer: Timer?
    private var recordingTimer: Timer?

    init() {
        startHealthPolling()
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
            let wasRecording = recording
            recording = health.recording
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
            onRecordingChanged?(true)
            startRecordingTimer()
        } catch {
            // Error handled silently — server offline state will reflect.
        }
    }

    @MainActor
    func stopRecording() async {
        do {
            _ = try await ScribeAPI.shared.stopRecording()
            recording = false
            onRecordingChanged?(false)
            stopRecordingTimer()
        } catch {
            // Error handled silently.
        }
    }

    private func startRecordingTimer() {
        recordingElapsed = 0
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.recordingElapsed += 1
            }
        }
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
        } catch {
            // Keep existing profile on error.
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
