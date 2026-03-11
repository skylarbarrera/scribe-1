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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab: Tab = .meetings
    @Namespace private var tabIndicator

    var body: some View {
        if !state.hasCompletedOnboarding {
            OnboardingView()
                .environment(state)
        } else {
            VStack(spacing: 0) {
                // Header area
                VStack(alignment: .leading, spacing: 10) {
                    header
                    tabBar
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 8)

                // Separator between header and content
                Rectangle()
                    .fill(.separator.opacity(0.4))
                    .frame(height: 0.5)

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
                .transition(reduceMotion ? .identity : .asymmetric(
                    insertion: .opacity.combined(with: .move(edge: .trailing)),
                    removal: .opacity.combined(with: .move(edge: .leading))
                ))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: selectedTab)
            }
            .frame(width: 320, height: 480)
            .background(.ultraThinMaterial)
            .modifier(SkeletonPhaseProvider())
        }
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
        HStack(spacing: 8) {
            Image(headerIconName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)

            Text("Whisker")
                .font(.system(size: 14, weight: .semibold))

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
                            .font(.system(size: 11, weight: .semibold))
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
                        .font(.system(size: 11))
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
                            .font(.system(size: 11, weight: .semibold))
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
        HStack(spacing: 16) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tab.rawValue.uppercased())
                        .font(.system(size: 12, weight: .medium))
                        .tracking(0.5)
                        .foregroundStyle(selectedTab == tab ? .primary : .secondary)
                        .padding(.bottom, 4)
                        .overlay(alignment: .bottom) {
                            if selectedTab == tab {
                                Rectangle()
                                    .fill(Color.primary)
                                    .frame(height: 2)
                                    .matchedGeometryEffect(id: "tabIndicator", in: tabIndicator)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }
}

#Preview {
    PopoverView()
        .environment(AppState())
}
