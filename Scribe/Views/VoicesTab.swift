import SwiftUI

struct VoicesTab: View {
    @Environment(AppState.self) private var state
    @State private var viewModel = VoicesViewModel()
    @State private var showEnrollSheet = false

    var body: some View {
        VStack(spacing: 0) {
            // Speaker list
            if state.speakers.isEmpty && !showEnrollSheet {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(state.speakers) { speaker in
                            SpeakerRow(speaker: speaker) {
                                Task { await state.deleteSpeaker(name: speaker.name) }
                            }
                            if speaker.id != state.speakers.last?.id {
                                Divider()
                                    .padding(.leading, 52)
                            }
                        }
                    }
                }
            }

            Divider()

            // Enrollment form
            enrollmentForm
                .padding(12)
        }
        .task {
            await state.refreshSpeakers()
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.wave.2")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("No Voices Enrolled")
                .font(.headline)
            Text("Enroll voices below so Scribe can identify speakers in meetings.")
                .font(.caption)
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
                .font(.callout)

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
                    .font(.callout)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(viewModel.recorder.isRecording ? .red : .accentColor)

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
                    .font(.callout)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isEnrolling || viewModel.recorder.isRecording || viewModel.recorder.recordedData == nil)
            }

            if let error = viewModel.enrollmentError {
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.red)
            }

            if viewModel.enrollmentSuccess {
                Text("Voice enrolled successfully!")
                    .font(.caption2)
                    .foregroundStyle(.green)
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
    let onDelete: () -> Void

    @State private var showDeleteConfirm = false

    var body: some View {
        HStack(spacing: 10) {
            AvatarView(name: speaker.name, size: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(speaker.name)
                    .font(.subheadline.weight(.medium))
                if let email = speaker.email {
                    Text(email)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .contextMenu {
            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .confirmationDialog("Delete \(speaker.name)?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive, action: onDelete)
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
