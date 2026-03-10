import SwiftUI

enum Tab: String, CaseIterable {
    case meetings = "Meetings"
    case voices = "Voices"
    case account = "Account"

    var icon: String {
        switch self {
        case .meetings: "list.bullet.rectangle"
        case .voices: "waveform"
        case .account: "person.circle"
        }
    }

    var filledIcon: String {
        switch self {
        case .meetings: "list.bullet.rectangle.fill"
        case .voices: "waveform"
        case .account: "person.circle.fill"
        }
    }
}

struct PopoverView: View {
    @Environment(AppState.self) private var state
    @State private var selectedTab: Tab = .meetings
    @Namespace private var tabIndicator

    var body: some View {
        VStack(spacing: 0) {
            // Header bar
            header
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 4)

            Rectangle()
                .fill(.linearGradient(colors: [.primary.opacity(0.06), .clear], startPoint: .top, endPoint: .bottom))
                .frame(height: 3)

            // Tab content
            Group {
                switch selectedTab {
                case .meetings:
                    MeetingsTab()
                case .voices:
                    VoicesTab()
                case .account:
                    AccountTab()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity.combined(with: .offset(y: 4)))
            .animation(.easeOut(duration: 0.2), value: selectedTab)

            Divider()

            // Tab bar
            tabBar
        }
        .frame(width: 320, height: 480)
        .background(.ultraThinMaterial)
        .modifier(SkeletonPhaseProvider())
    }

    // MARK: - Header

    /// The asset name for the header cat icon, matching current app state.
    private var headerIconName: String {
        if state.recording {
            let frames = ["ListeningFrame1", "ListeningFrame2", "ListeningFrame3"]
            let idx = Int(state.recordingElapsed * 4) % frames.count
            return frames[idx]
        } else if state.transcribing {
            let frames = ["WritingFrame1", "WritingFrame2", "WritingFrame3"]
            let idx = Int(Date().timeIntervalSinceReferenceDate * 3) % frames.count
            return frames[idx]
        }
        return "TrayIcon"
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(headerIconName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)

            Text("Whisker")
                .font(.headline)

            Spacer()

            if state.recording {
                RecordingBadge(elapsed: state.recordingElapsed)

                Button {
                    Task { await state.stopRecording() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 8))
                        Text("Stop")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: .systemRed), in: Capsule())
                }
                .buttonStyle(.plain)
            } else if state.transcribing {
                HStack(spacing: 4) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Transcribing")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                StatusBadge(online: state.serverOnline)

                Button {
                    Task { await state.startRecording() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "mic.fill")
                            .font(.system(size: 9))
                        Text("Record")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: .systemRed), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!state.serverOnline)
                .opacity(state.serverOnline ? 1 : 0.4)
            }
        }
    }

    // MARK: - Tab Bar

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: selectedTab == tab ? tab.filledIcon : tab.icon)
                            .font(.system(size: 18))
                        Text(tab.rawValue)
                            .font(.caption2)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .foregroundStyle(selectedTab == tab ? .white : .white.opacity(0.5))
                    .background(alignment: .bottom) {
                        if selectedTab == tab {
                            Capsule()
                                .fill(.white)
                                .frame(width: 24, height: 3)
                                .offset(y: -2)
                                .matchedGeometryEffect(id: "tabIndicator", in: tabIndicator)
                        }
                    }
                }
                .buttonStyle(PressableButton())
            }
        }
        .frame(height: 44)
        .background(Color(nsColor: .init(white: 0.12, alpha: 1)))
    }
}

#Preview {
    PopoverView()
        .environment(AppState())
}
