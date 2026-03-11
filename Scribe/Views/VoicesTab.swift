import SwiftUI

struct VoicesTab: View {
    @Environment(AppState.self) private var state
    @State private var viewModel = VoicesViewModel()

    var body: some View {
        VStack(spacing: 0) {
            if !state.speakersFetched {
                VoicesTabSkeleton()
                    .transition(.opacity)
            } else if state.speakers.isEmpty {
                emptyState
                    .transition(.opacity)
            } else {
                FadingScrollView {
                    LazyVStack(spacing: 0) {
                        // Show user's own voice first if enrolled
                        if let ownSpeaker = ownVoice {
                            SpeakerRow(
                                speaker: ownSpeaker,
                                isOwnVoice: true,
                                onDelete: nil
                            )
                            .staggeredEntrance(index: 0, total: state.speakers.count)
                            if otherSpeakers.count > 0 {
                                ListDivider()
                            }
                        }

                        let staggerOffset = ownVoice != nil ? 1 : 0
                        ForEach(Array(otherSpeakers.enumerated()), id: \.element.id) { idx, speaker in
                            SpeakerRow(
                                speaker: speaker,
                                isOwnVoice: false,
                                onDelete: {
                                    Task { await state.deleteSpeaker(name: speaker.name) }
                                }
                            )
                            .staggeredEntrance(index: idx + staggerOffset, total: state.speakers.count)
                            if idx < otherSpeakers.count - 1 {
                                ListDivider()
                            }
                        }
                    }
                }
                .transition(.opacity)
            }

            ListDivider(leadingInset: 0)

            // Enrollment form
            enrollmentForm
                .padding(12)
        }
        .animation(.easeOut(duration: 0.25), value: state.speakersFetched)
        .task {
            await state.refreshSpeakers()
        }
    }

    /// The signed-in user's own voice profile, if enrolled.
    private var ownVoice: Speaker? {
        state.speakers.first { state.isCurrentUser(email: $0.email) }
    }

    /// All speakers except the user's own voice.
    private var otherSpeakers: [Speaker] {
        state.speakers.filter { !state.isCurrentUser(email: $0.email) }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.wave.2")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
            Text("No voices enrolled")
                .font(.system(size: 15, weight: .semibold))
            Text("Record a quick clip to teach Whisker who's who.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 24)
    }

    // MARK: - Enrollment Form

    private var enrollmentForm: some View {
        VStack(spacing: 8) {
            TextField("Speaker name", text: $viewModel.enrollName)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13))

            HStack(spacing: 8) {
                // Record button
                Button {
                    if viewModel.recorder.isRecording {
                        viewModel.recorder.stopRecording()
                    } else {
                        viewModel.recorder.startRecording()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: viewModel.recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                        if viewModel.recorder.isRecording {
                            Text(formattedRecordingTime)
                                .monospacedDigit()
                        } else {
                            Text("Record")
                        }
                    }
                    .font(.system(size: 13))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(viewModel.recorder.isRecording ? Color(nsColor: .systemRed) : Color.accentColor)
                .buttonStyle(PressableButton())
                .handCursorOnHover()

                // Enroll button
                Button {
                    Task {
                        await viewModel.enrollSpeaker(state: state)
                    }
                } label: {
                    HStack(spacing: 4) {
                        if viewModel.isEnrolling {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(viewModel.enrollmentSuccess ? "Enrolled!" : "Enroll")
                    }
                    .font(.system(size: 13))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PressableButton())
                .handCursorOnHover()
                .disabled(viewModel.isEnrolling || viewModel.recorder.isRecording || viewModel.recorder.recordedData == nil)
            }

            if let error = viewModel.enrollmentError {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(Color(nsColor: .systemRed))
            }

            if viewModel.enrollmentSuccess {
                Text("Voice enrolled successfully!")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(nsColor: .systemGreen))
            }
        }
    }

    private var formattedRecordingTime: String {
        let s = Int(viewModel.recorder.elapsed)
        return String(format: "0:%02d", s)
    }
}

// MARK: - Speaker Row

struct SpeakerRow: View {
    let speaker: Speaker
    let isOwnVoice: Bool
    let onDelete: (() -> Void)?

    @State private var showDeleteConfirm = false

    var body: some View {
        HStack(spacing: 10) {
            AvatarView(name: speaker.name, size: 32)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(speaker.name)
                        .font(.system(size: 13, weight: .medium))
                    if isOwnVoice {
                        Text("Your Voice")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.accentColor, in: Capsule())
                    }
                }
                if let email = speaker.email {
                    Text(email)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .hoverHighlight()
        .contextMenu {
            if !isOwnVoice, onDelete != nil {
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .confirmationDialog("Delete \(speaker.name)?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) { onDelete?() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove the voice profile for \(speaker.name).")
        }
    }
}

#Preview {
    VoicesTab()
        .environment(AppState())
        .frame(width: 320, height: 400)
}
