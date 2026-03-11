import Foundation

struct Meeting: Identifiable, Codable {
    let id: UUID
    var title: String
    var date: Date
    var duration: TimeInterval
    var speakers: [String]
    var segments: [TranscriptSegment]
    var hasUnknownSpeakers: Bool
    var filePath: String?
    var summary: String?
    var actionItems: [String]?
    var ranOverInto: String?

    struct TranscriptSegment: Identifiable, Codable {
        let id: UUID
        var speaker: String
        var text: String
        var start: Double
        var end: Double

        init(id: UUID = UUID(), speaker: String, text: String, start: Double, end: Double) {
            self.id = id
            self.speaker = speaker
            self.text = text
            self.start = start
            self.end = end
        }
    }

    init(
        id: UUID = UUID(),
        title: String,
        date: Date,
        duration: TimeInterval,
        speakers: [String],
        segments: [TranscriptSegment] = [],
        hasUnknownSpeakers: Bool = false,
        filePath: String? = nil,
        summary: String? = nil,
        actionItems: [String]? = nil,
        ranOverInto: String? = nil
    ) {
        self.id = id
        self.title = title
        self.date = date
        self.duration = duration
        self.speakers = speakers
        self.segments = segments
        self.hasUnknownSpeakers = hasUnknownSpeakers
        self.filePath = filePath
        self.summary = summary
        self.actionItems = actionItems
        self.ranOverInto = ranOverInto
    }
}

// MARK: - Mock Data

extension Meeting {
    static let mockMeetings: [Meeting] = {
        let cal = Calendar.current
        let now = Date()
        return [
            Meeting(
                title: "Weekly Standup",
                date: cal.date(byAdding: .hour, value: -2, to: now)!,
                duration: 1800,
                speakers: ["Alice", "Bob", "Charlie"],
                segments: [
                    .init(speaker: "Alice", text: "Good morning everyone. Let's start with updates.", start: 0, end: 4.5),
                    .init(speaker: "Bob", text: "I finished the API integration yesterday.", start: 4.5, end: 8.2),
                    .init(speaker: "Charlie", text: "Nice. I'm still working on the frontend components.", start: 8.2, end: 12.0),
                    .init(speaker: "Alice", text: "How's the timeline looking?", start: 12.0, end: 14.1),
                    .init(speaker: "Charlie", text: "Should be done by end of day.", start: 14.1, end: 16.5),
                ],
                filePath: NSHomeDirectory() + "/Documents/Scribe/weekly-standup.wav"
            ),
            Meeting(
                title: "Design Review",
                date: cal.date(byAdding: .day, value: -1, to: now)!,
                duration: 2700,
                speakers: ["Diana", "Eve"],
                segments: [
                    .init(speaker: "Diana", text: "Let's review the new mockups.", start: 0, end: 3.0),
                    .init(speaker: "Eve", text: "I like the direction. The colors work well.", start: 3.0, end: 7.0),
                ]
            ),
            Meeting(
                title: "Sprint Planning",
                date: cal.date(byAdding: .day, value: -2, to: now)!,
                duration: 3600,
                speakers: ["Alice", "Bob", "SPEAKER_00"],
                segments: [
                    .init(speaker: "Alice", text: "Let's plan the next sprint.", start: 0, end: 3.0),
                    .init(speaker: "SPEAKER_00", text: "I think we should prioritize the auth module.", start: 3.0, end: 7.5),
                ],
                hasUnknownSpeakers: true
            ),
            Meeting(
                title: "1:1 with Manager",
                date: cal.date(byAdding: .day, value: -3, to: now)!,
                duration: 1800,
                speakers: ["Frank"],
                segments: [
                    .init(speaker: "Frank", text: "How are things going?", start: 0, end: 2.0),
                ]
            ),
            Meeting(
                title: "Product Demo",
                date: cal.date(byAdding: .day, value: -5, to: now)!,
                duration: 2400,
                speakers: ["Alice", "Diana", "Eve", "Bob"],
                segments: [
                    .init(speaker: "Alice", text: "Welcome to the demo.", start: 0, end: 2.5),
                    .init(speaker: "Diana", text: "Let me show the new features.", start: 2.5, end: 5.0),
                ]
            ),
        ]
    }()
}
