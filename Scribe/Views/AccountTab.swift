import SwiftUI

struct AccountTab: View {
    @Environment(AppState.self) private var state
    @State private var viewModel = AccountViewModel()

    var body: some View {
        Group {
            if !state.accountFetched {
                AccountTabSkeleton()
                    .transition(.opacity)
            } else {
                FadingScrollView {
                    VStack(spacing: 16) {
                        // Profile header
                        profileHeader
                            .padding(.top, 8)

                        // Stats grid
                        statsGrid

                        ListDivider(leadingInset: 0)

                        // Settings section
                        settingsSection

                        ListDivider(leadingInset: 0)

                        // Calendar connection
                        calendarSection

                        Spacer()
                    }
                    .padding(.horizontal, 12)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: state.accountFetched)
        .task {
            await state.refreshCalendarStatus()
        }
    }

    // MARK: - Profile Header

    private var profileHeader: some View {
        VStack(spacing: 8) {
            if let nsImage = state.profileImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.circle.fill")
                    .resizable()
                    .frame(width: 56, height: 56)
                    .foregroundStyle(.secondary)
            }

            if let name = state.profileName {
                Text(name)
                    .font(.system(size: 15, weight: .semibold))
            }

            if let email = state.calendarEmail {
                Text(email)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Stats

    private var statsGrid: some View {
        HStack(spacing: 8) {
            StatBox(
                title: "Voices",
                value: "\(state.speakers.count)",
                icon: "person.wave.2"
            )
            StatBox(
                title: "Meetings",
                value: "\(state.meetings.count)",
                icon: "calendar"
            )
        }
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Settings")
                .font(.system(size: 15, weight: .semibold))

            // Save location
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Save Location")
                        .font(.system(size: 13))
                    Text(abbreviatedPath(state.savePath))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                Button("Change") {
                    viewModel.chooseSaveLocation(state: state)
                }
                .buttonStyle(PressableButton())
                .controlSize(.small)
                .handCursorOnHover()
            }
        }
    }

    // MARK: - Calendar

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Google Calendar")
                .font(.system(size: 15, weight: .semibold))

            if state.calendarConnected {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color(nsColor: .systemGreen))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Connected")
                            .font(.system(size: 13))
                        if let email = state.calendarEmail {
                            Text(email)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button("Disconnect") {
                        Task { await state.disconnectCalendar() }
                    }
                    .buttonStyle(PressableButton())
                    .controlSize(.small)
                    .tint(Color(nsColor: .systemRed))
                    .handCursorOnHover()
                }
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Not Connected")
                            .font(.system(size: 13))
                        Text("Connect to auto-title meetings and find attendees.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Connect") {
                        Task { await state.startOAuthFlow() }
                    }
                    .buttonStyle(PressableButton())
                    .controlSize(.small)
                    .handCursorOnHover()
                    .disabled(!state.serverOnline)
                }
            }

            // Your Voice enrollment prompt
            if state.calendarConnected && !userIsEnrolled {
                yourVoicePrompt
            }
        }
    }

    private var userIsEnrolled: Bool {
        guard let email = state.calendarEmail else { return false }
        return state.speakers.contains { $0.email == email }
    }

    private var yourVoicePrompt: some View {
        HStack(spacing: 8) {
            Image(systemName: "mic.badge.plus")
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text("Enroll Your Voice")
                    .font(.system(size: 12, weight: .semibold))
                Text("Go to Voices tab to enroll so Whisker can identify you in meetings.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Helpers

    private func abbreviatedPath(_ path: String) -> String {
        path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }
}

#Preview {
    AccountTab()
        .environment(AppState())
        .frame(width: 320, height: 400)
}
