import SwiftUI

struct MeetingDetail: View {
    @Binding var meeting: Meeting
    let viewModel: MeetingsViewModel
    let speakers: [String]
    var imageForName: ((String) -> NSImage?)? = nil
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
                            .font(.system(size: 13, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 13))
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .handCursorOnHover()

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            ListDivider(leadingInset: 0)

            FadingScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Header
                    VStack(alignment: .leading, spacing: 4) {
                        Text(meeting.title)
                            .font(.system(size: 15, weight: .semibold))

                        HStack(spacing: 8) {
                            Text(meeting.date.formatted(date: .abbreviated, time: .shortened))
                            Text("·")
                            Text(viewModel.formattedDuration(meeting.duration))
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                        if let next = meeting.ranOverInto {
                            Text("Ran over into \(next)")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 12)

                    // Unknown speakers callout
                    if meeting.hasUnknownSpeakers {
                        unknownSpeakersCallout
                            .padding(.horizontal, 12)
                    }

                    // File path
                    if let filePath = meeting.filePath {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.fill")
                                .foregroundStyle(.secondary)
                                .font(.system(size: 12))
                            Text(URL(fileURLWithPath: filePath).lastPathComponent)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Button {
                                let url = URL(fileURLWithPath: filePath)
                                NSWorkspace.shared.activateFileViewerSelecting([url])
                            } label: {
                                Text("Show in Finder")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .handCursorOnHover()
                        }
                        .padding(.horizontal, 12)
                    }

                    // Summary
                    if let summary = meeting.summary {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Summary")
                                .font(.system(size: 15, weight: .semibold))
                            Text(summary)
                                .font(.system(size: 13))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                        .padding(.horizontal, 12)
                    }

                    // Action items
                    if let items = meeting.actionItems, !items.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Action Items")
                                .font(.system(size: 15, weight: .semibold))
                            ForEach(items, id: \.self) { item in
                                HStack(alignment: .top, spacing: 6) {
                                    Image(systemName: "checkmark.circle")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .padding(.top, 1)
                                    Text(item)
                                        .font(.system(size: 13))
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }

                    ListDivider(leadingInset: 0)

                    // Transcript
                    if meeting.segments.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "text.bubble")
                                .font(.system(size: 15))
                                .foregroundStyle(.secondary)
                            Text("No Transcript Yet")
                                .font(.system(size: 13, weight: .medium))
                            Text("Transcript will appear here once processing completes.")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                        .padding(.horizontal, 24)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Transcript")
                                .font(.system(size: 15, weight: .semibold))
                                .padding(.horizontal, 12)

                            ForEach(meeting.segments) { segment in
                                SegmentRow(
                                    segment: segment,
                                    availableSpeakers: allSpeakers,
                                    imageForName: imageForName,
                                    onAssign: { newSpeaker in
                                        viewModel.assignSpeaker(
                                            in: &meeting,
                                            segmentID: segment.id,
                                            newSpeaker: newSpeaker
                                        )
                                    }
                                )
                                .hoverHighlight()
                            }
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .navigationBarBackButtonHidden(true)
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    private var allSpeakers: [String] {
        let enrolled = speakers
        let meetingSpeakers = meeting.speakers
        return Array(Set(enrolled + meetingSpeakers)).sorted()
    }

    private var unknownSpeakersCallout: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color(nsColor: .systemOrange))
            VStack(alignment: .leading, spacing: 2) {
                Text("Unknown Speakers")
                    .font(.system(size: 12, weight: .semibold))
                Text("Some speakers couldn't be identified. Tap a name to assign.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .systemOrange).opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Segment Row

struct SegmentRow: View {
    let segment: Meeting.TranscriptSegment
    let availableSpeakers: [String]
    var imageForName: ((String) -> NSImage?)? = nil
    let onAssign: (String) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            AvatarView(name: segment.speaker, size: 24, image: imageForName?(segment.speaker))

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
                        .font(.system(size: 12, weight: .semibold))
                    } else {
                        Text(segment.speaker)
                            .font(.system(size: 12, weight: .semibold))
                    }

                    Text(formattedTimestamp)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }

                Text(segment.text)
                    .font(.system(size: 13))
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
    @Previewable @State var meeting = Meeting(
        title: "Test Recording",
        date: Date(),
        duration: 120,
        speakers: ["Alice"],
        filePath: NSHomeDirectory() + "/Documents/Scribe/test.wav"
    )
    NavigationStack {
        MeetingDetail(
            meeting: $meeting,
            viewModel: MeetingsViewModel(),
            speakers: ["Alice", "Bob", "Charlie"]
        )
    }
    .frame(width: 320, height: 400)
}
