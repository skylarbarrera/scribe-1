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
}

struct PopoverView: View {
    @Environment(AppState.self) private var state
    @State private var selectedTab: Tab = .meetings

    var body: some View {
        VStack(spacing: 0) {
            // Header bar
            header
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 4)

            Divider()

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

            Divider()

            // Tab bar
            tabBar
                .padding(.vertical, 6)
        }
        .frame(width: 320, height: 480)
        .background(.ultraThinMaterial)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("Scribe")
                .font(.headline)

            Spacer()

            if state.recording {
                RecordingBadge(elapsed: state.recordingElapsed)
            } else {
                StatusBadge(online: state.serverOnline)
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
                    VStack(spacing: 2) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16))
                        Text(tab.rawValue)
                            .font(.caption2)
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(selectedTab == tab ? .primary : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    PopoverView()
        .environment(AppState())
}
