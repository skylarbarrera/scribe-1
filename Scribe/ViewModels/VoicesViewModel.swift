import Foundation

@Observable
final class VoicesViewModel {
    var enrollName = ""
    var isEnrolling = false
    var enrollmentError: String?
    var enrollmentSuccess = false

    let recorder = AudioRecorder()

    func enrollSpeaker(state: AppState) async {
        guard !enrollName.trimmingCharacters(in: .whitespaces).isEmpty else {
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
            _ = try await ScribeAPI.shared.enrollSpeaker(
                name: enrollName.trimmingCharacters(in: .whitespaces),
                audioData: audioData
            )
            enrollmentSuccess = true
            enrollName = ""
            recorder.cleanup()
            await state.refreshSpeakers()

            // Reset success after a delay.
            try? await Task.sleep(for: .seconds(2))
            enrollmentSuccess = false
        } catch {
            enrollmentError = error.localizedDescription
        }

        isEnrolling = false
    }

    func reset() {
        enrollName = ""
        enrollmentError = nil
        enrollmentSuccess = false
        recorder.cleanup()
    }
}
