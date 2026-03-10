import Foundation

@Observable
final class MeetingsViewModel {
    var selectedMeeting: Meeting?

    func assignSpeaker(in meeting: inout Meeting, segmentID: UUID, newSpeaker: String) {
        if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
            meeting.segments[idx].speaker = newSpeaker
        }
        // Recalculate unknown speakers flag.
        meeting.hasUnknownSpeakers = meeting.speakers.contains { $0.hasPrefix("SPEAKER_") }
    }

    func formattedDuration(_ duration: TimeInterval) -> String {
        let m = Int(duration) / 60
        let s = Int(duration) % 60
        if m >= 60 {
            let h = m / 60
            return String(format: "%dh %dm", h, m % 60)
        }
        return String(format: "%dm %ds", m, s)
    }

    func formattedDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    func formattedTimestamp(_ seconds: Double) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d:%02d", m, s)
    }
}
