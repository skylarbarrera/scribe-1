import SwiftUI

struct MeetingsTab: View {
    @Environment(AppState.self) private var state
    @State private var viewModel = MeetingsViewModel()
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if !state.meetingsFetched {
                    MeetingsTabSkeleton()
                        .transition(.opacity)
                } else {
                    FadingScrollView {
                        LazyVStack(spacing: 0) {
                            if state.meetings.isEmpty {
                                emptyState
                            } else {
                                ForEach(Array(state.meetings.enumerated()), id: \.element.id) { idx, meeting in
                                    MeetingRow(meeting: meeting, viewModel: viewModel, imageForName: state.avatarImage)
                                        .staggeredEntrance(index: idx, total: state.meetings.count)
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
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.25), value: state.meetingsFetched)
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
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
            Text("No meetings yet")
                .font(.system(size: 15, weight: .semibold))
            Text("No meetings yet — join a call and Whisker will catch it.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 80)
        .padding(.horizontal, 24)
        .opacity(1)
        .onAppear {} // opacity animation handled by transition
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
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(viewModel.formattedDate(meeting.date))
                    Text("·")
                    Text(viewModel.formattedDuration(meeting.duration))
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }

            Spacer()

            if meeting.hasUnknownSpeakers {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(Color(nsColor: .systemOrange))
                    .font(.system(size: 12))
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 11))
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
