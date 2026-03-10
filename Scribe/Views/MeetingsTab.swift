import SwiftUI

struct MeetingsTab: View {
    @Environment(AppState.self) private var state
    @State private var viewModel = MeetingsViewModel()
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            FadingScrollView {
                LazyVStack(spacing: 0) {
                    if state.meetings.isEmpty {
                        emptyState
                    } else {
                        ForEach(state.meetings) { meeting in
                            MeetingRow(meeting: meeting, viewModel: viewModel, imageForName: state.avatarImage)
                                .hoverHighlight()
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    path.append(meeting.id)
                                }

                            if meeting.id != state.meetings.last?.id {
                                ListDivider()
                            }
                        }
                    }
                }
            }
            .navigationDestination(for: UUID.self) { meetingID in
                if let idx = state.meetings.firstIndex(where: { $0.id == meetingID }) {
                    @Bindable var boundState = state
                    MeetingDetail(
                        meeting: $boundState.meetings[idx],
                        viewModel: viewModel,
                        speakers: state.speakers.map(\.name),
                        imageForName: state.avatarImage
                    )
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "mic.badge.plus")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("No Meetings Yet")
                .font(.headline)
            Text("Hit record during your next call — Whisker handles the rest.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 80)
        .padding(.horizontal, 24)
    }
}

// MARK: - Meeting Row

struct MeetingRow: View {
    let meeting: Meeting
    let viewModel: MeetingsViewModel
    var imageForName: ((String) -> NSImage?)? = nil

    var body: some View {
        HStack(spacing: 10) {
            AvatarStack(names: meeting.speakers, imageForName: imageForName)

            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(viewModel.formattedDate(meeting.date))
                    Text("·")
                    Text(viewModel.formattedDuration(meeting.duration))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if meeting.hasUnknownSpeakers {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(Color(nsColor: .systemOrange))
                    .font(.caption)
            }

            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

#Preview {
    MeetingsTab()
        .environment(AppState())
        .frame(width: 320, height: 400)
}
