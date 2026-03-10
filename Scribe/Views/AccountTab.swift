import SwiftUI

struct AccountTab: View {
    @Environment(AppState.self) private var state
    @State private var viewModel = AccountViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Profile header
                profileHeader
                    .padding(.top, 8)

                // Stats grid
                statsGrid

                Divider()

                // Settings section
                settingsSection

                Divider()

                // Calendar connection
                calendarSection

                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .task {
            await state.refreshCalendarStatus()
            await state.refreshSpeakers()
        }
    }

    // MARK: - Profile Header

    private var profileHeader: some View {
        VStack(spacing: 8) {
            if let pictureURL = state.profilePicture, let url = URL(string: pictureURL) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Image(systemName: "person.circle.fill")
                        .resizable()
                        .foregroundStyle(.secondary)
                }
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
                    .font(.headline)
            }

            if let email = state.calendarEmail {
                Text(email)
                    .font(.caption)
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
                .font(.subheadline.weight(.semibold))

            // Save location
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Save Location")
                        .font(.callout)
                    Text(abbreviatedPath(state.savePath))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                Button("Change") {
                    viewModel.chooseSaveLocation(state: state)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    // MARK: - Calendar

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Google Calendar")
                .font(.subheadline.weight(.semibold))

            if state.calendarConnected {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Connected")
                            .font(.callout)
                        if let email = state.calendarEmail {
                            Text(email)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button("Disconnect") {
                        Task { await state.disconnectCalendar() }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.red)
                }
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Not Connected")
                            .font(.callout)
                        Text("Connect to auto-title meetings and find attendees.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Connect") {
                        Task { await state.startOAuthFlow() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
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
                .foregroundStyle(.blue)
            VStack(alignment: .leading, spacing: 2) {
                Text("Enroll Your Voice")
                    .font(.caption.weight(.semibold))
                Text("Go to Voices tab to enroll so Scribe can identify you in meetings.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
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
