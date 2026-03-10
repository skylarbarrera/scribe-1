import SwiftUI

struct MeetingDetail: View {
    @Binding var meeting: Meeting
    let viewModel: MeetingsViewModel
    let speakers: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Custom back bar
            HStack(spacing: 6) {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Back")
                            .font(.subheadline)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)

                Spacer()

                if let filePath = meeting.filePath {
                    Button {
                        let url = URL(fileURLWithPath: filePath)
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Show in Finder")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Header
                    VStack(alignment: .leading, spacing: 4) {
                        Text(meeting.title)
                            .font(.headline)

                        HStack(spacing: 8) {
                            Text(meeting.date.formatted(date: .abbreviated, time: .shortened))
                            Text("·")
                            Text(viewModel.formattedDuration(meeting.duration))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)

                    // Unknown speakers callout
                    if meeting.hasUnknownSpeakers {
                        unknownSpeakersCallout
                            .padding(.horizontal, 12)
                    }

                    Divider()

                    // Transcript
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Transcript")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)

                        ForEach(meeting.segments) { segment in
                            SegmentRow(
                                segment: segment,
                                availableSpeakers: allSpeakers,
                                onAssign: { newSpeaker in
                                    viewModel.assignSpeaker(
                                        in: &meeting,
                                        segmentID: segment.id,
                                        newSpeaker: newSpeaker
                                    )
                                }
                            )
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .navigationBarBackButtonHidden(true)
    }

    private var allSpeakers: [String] {
        let enrolled = speakers
        let meetingSpeakers = meeting.speakers
        return Array(Set(enrolled + meetingSpeakers)).sorted()
    }

    private var unknownSpeakersCallout: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Unknown Speakers")
                    .font(.caption.weight(.semibold))
                Text("Some speakers couldn't be identified. Tap a name to assign.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Segment Row

struct SegmentRow: View {
    let segment: Meeting.TranscriptSegment
    let availableSpeakers: [String]
    let onAssign: (String) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            AvatarView(name: segment.speaker, size: 24)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if segment.speaker.hasPrefix("SPEAKER_") {
                        // Editable picker for unknown speakers.
                        Picker(segment.speaker, selection: Binding(
                            get: { segment.speaker },
                            set: { onAssign($0) }
                        )) {
                            Text(segment.speaker).tag(segment.speaker)
                            Divider()
                            ForEach(availableSpeakers.filter { !$0.hasPrefix("SPEAKER_") }, id: \.self) { name in
                                Text(name).tag(name)
                            }
                        }
                        .pickerStyle(.menu)
                        .fixedSize()
                        .font(.caption.weight(.semibold))
                    } else {
                        Text(segment.speaker)
                            .font(.caption.weight(.semibold))
                    }

                    Text(formattedTimestamp)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Text(segment.text)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
    }

    private var formattedTimestamp: String {
        let m = Int(segment.start) / 60
        let s = Int(segment.start) % 60
        return String(format: "%d:%02d", m, s)
    }
}

#Preview {
    @Previewable @State var meeting = Meeting.mockMeetings[2]
    NavigationStack {
        MeetingDetail(
            meeting: $meeting,
            viewModel: MeetingsViewModel(),
            speakers: ["Alice", "Bob", "Charlie"]
        )
    }
    .frame(width: 320, height: 400)
}
