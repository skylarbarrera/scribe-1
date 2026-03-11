import SwiftUI

struct OnboardingView: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var showNameField = false
    @State private var typedName = ""
    @State private var connecting = false

    // Voice enrollment
    @State private var recorder = AudioRecorder()
    @State private var isEnrolling = false
    @State private var enrollmentError: String?
    @State private var enrollmentDone = false

    // Ready screen auto-dismiss
    @State private var autoDismissProgress: CGFloat = 0

    // Welcome animations
    @State private var showCat = false
    @State private var showTitle = false
    @State private var showSubtitle = false
    @State private var showActions = false
    @State private var wiggling = false

    var body: some View {
        VStack {
            Group {
                switch step {
                case 0: welcomeScreen
                case 1: voiceScreen
                default: readyScreen
                }
            }
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
        }
        .frame(width: 320, height: 480)
        .background(.ultraThinMaterial)
        .animation(reduceMotion ? .none : .spring(response: 0.4, dampingFraction: 0.85), value: step)
    }

    // MARK: - Screen 1: Welcome

    private var welcomeScreen: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 16) {
                catIcon("ListeningFrame1", wiggle: true)
                    .scaleEffect(showCat ? 1 : 0.3)
                    .opacity(showCat ? 1 : 0)
                    .rotationEffect(.degrees(wiggling ? 3 : -3))

                Text("Welcome to Whisker")
                    .font(.system(size: 28, weight: .regular, design: .serif))
                    .opacity(showTitle ? 1 : 0)
                    .offset(y: showTitle ? 0 : 12)

                Text("Private meeting notes, right from your menu bar.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .opacity(showSubtitle ? 1 : 0)
                    .offset(y: showSubtitle ? 0 : 10)
            }
            .padding(.horizontal, 32)

            Spacer()

            VStack(spacing: 12) {
                if showNameField {
                    nameEntryField
                } else {
                    googleSignInButton
                }

                if !showNameField {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            showNameField = true
                        }
                    } label: {
                        Text("Just type your name")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .handCursorOnHover()
                } else {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            showNameField = false
                        }
                    } label: {
                        Text("Sign in with Google instead")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .handCursorOnHover()
                }
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
            .opacity(showActions ? 1 : 0)
            .offset(y: showActions ? 0 : 15)
        }
        .onAppear { startWelcomeAnimations() }
    }

    private func startWelcomeAnimations() {
        guard !reduceMotion else {
            showCat = true
            showTitle = true
            showSubtitle = true
            showActions = true
            return
        }

        // Cat bounces in
        withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15)) {
            showCat = true
        }

        // Gentle wiggle loop
        withAnimation(
            .easeInOut(duration: 0.8)
            .repeatForever(autoreverses: true)
            .delay(0.6)
        ) {
            wiggling = true
        }

        // Title fades up
        withAnimation(.easeOut(duration: 0.4).delay(0.4)) {
            showTitle = true
        }

        // Subtitle fades up
        withAnimation(.easeOut(duration: 0.4).delay(0.6)) {
            showSubtitle = true
        }

        // Buttons fade up
        withAnimation(.easeOut(duration: 0.4).delay(0.85)) {
            showActions = true
        }
    }

    private var googleSignInButton: some View {
        Button {
            connecting = true
            Task {
                await state.startOAuthFlow()
                connecting = false
                if state.calendarConnected {
                    advanceStep()
                }
            }
        } label: {
            HStack(spacing: 8) {
                if connecting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 14))
                }
                Text("Sign in with Google")
                    .font(.system(size: 14, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .buttonStyle(PressableButton())
        .disabled(connecting || !state.serverOnline)
        .opacity(state.serverOnline ? 1 : 0.5)
    }

    private var nameEntryField: some View {
        VStack(spacing: 10) {
            TextField("Your name", text: $typedName)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 14))

            Button {
                let trimmed = typedName.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { return }
                UserDefaults.standard.set(trimmed, forKey: "userName")
                advanceStep()
            } label: {
                Text("Continue")
                    .font(.system(size: 14, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .buttonStyle(PressableButton())
            .disabled(typedName.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    // MARK: - Screen 2: Voice Enrollment

    private var voiceScreen: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 12) {
                Text("Teach Whisker your voice")
                    .font(.system(size: 20, weight: .semibold))

                Text("Record a short clip so Whisker can identify you in meetings.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)

            Spacer()

            VStack(spacing: 12) {
                TextField("Speaker name", text: Binding(
                    get: { enrollmentSpeakerName },
                    set: { typedName = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13))

                HStack(spacing: 8) {
                    Button {
                        if recorder.isRecording {
                            recorder.stopRecording()
                        } else {
                            recorder.startRecording()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                            if recorder.isRecording {
                                Text(formattedElapsed)
                                    .monospacedDigit()
                            } else {
                                Text("Record")
                            }
                        }
                        .font(.system(size: 13))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(recorder.isRecording ? Color(nsColor: .systemRed) : Color.accentColor)
                    .buttonStyle(PressableButton())
                    .handCursorOnHover()

                    Button {
                        Task { await enrollVoice() }
                    } label: {
                        HStack(spacing: 4) {
                            if isEnrolling {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text(enrollmentDone ? "Enrolled!" : "Enroll")
                        }
                        .font(.system(size: 13))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PressableButton())
                    .handCursorOnHover()
                    .disabled(isEnrolling || recorder.isRecording || recorder.recordedData == nil)
                }

                if let error = enrollmentError {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(Color(nsColor: .systemRed))
                }

                if enrollmentDone {
                    Text("Voice enrolled successfully!")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(nsColor: .systemGreen))
                }
            }
            .padding(.horizontal, 32)

            Spacer()

            Button {
                advanceStep()
            } label: {
                Text("Skip for now")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .handCursorOnHover()
            .padding(.bottom, 40)
        }
    }

    // MARK: - Screen 3: Ready

    private var readyScreen: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 16) {
                catIcon("WritingFrame1", wiggle: false)

                Text("You're all set.")
                    .font(.system(size: 28, weight: .regular, design: .serif))

                Text("Whisker will automatically catch your meetings.\nClick the cat in your menu bar anytime.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)

            Spacer()

            Button {
                completeOnboarding()
            } label: {
                Text("Get Started")
                    .font(.system(size: 14, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .buttonStyle(PressableButton())
            .overlay {
                Circle()
                    .trim(from: 0, to: autoDismissProgress)
                    .stroke(Color.accentColor.opacity(0.4), lineWidth: 2)
                    .frame(width: 40, height: 40)
                    .rotationEffect(.degrees(-90))
                    .allowsHitTesting(false)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, -24)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
            .task {
                // Auto-dismiss after 3 seconds.
                withAnimation(.linear(duration: 3)) {
                    autoDismissProgress = 1
                }
                try? await Task.sleep(for: .seconds(3))
                completeOnboarding()
            }
        }
    }

    // MARK: - Helpers

    private var enrollmentSpeakerName: String {
        if let name = state.profileName, !name.isEmpty { return name }
        return typedName
    }

    private var formattedElapsed: String {
        let s = Int(recorder.elapsed)
        return String(format: "0:%02d", s)
    }

    private func catIcon(_ name: String, wiggle: Bool) -> some View {
        Image(name)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 48, height: 48)
    }

    private func advanceStep() {
        withAnimation(reduceMotion ? .none : .spring(response: 0.4, dampingFraction: 0.85)) {
            step += 1
        }
    }

    private func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        state.hasCompletedOnboarding = true
    }

    private func enrollVoice() async {
        let name = enrollmentSpeakerName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            enrollmentError = "Please enter a name."
            return
        }
        guard let audioData = recorder.recordedData else {
            enrollmentError = "No recording. Please record a voice sample."
            return
        }

        isEnrolling = true
        enrollmentError = nil

        do {
            _ = try await ScribeAPI.shared.enrollSpeaker(name: name, audioData: audioData)
            enrollmentDone = true
            recorder.cleanup()
            await state.refreshSpeakers()

            try? await Task.sleep(for: .seconds(1))
            advanceStep()
        } catch {
            enrollmentError = error.localizedDescription
        }

        isEnrolling = false
    }
}

#Preview {
    OnboardingView()
        .environment(AppState())
}
