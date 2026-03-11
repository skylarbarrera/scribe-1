import SwiftUI

struct PulseModifier: ViewModifier {
    @State private var isPulsing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduceMotion ? 1.0 : (isPulsing ? 1.0 : 0.75))
            .opacity(reduceMotion ? 0.7 : (isPulsing ? 1.0 : 0.4))
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 0.8)
                    .repeatForever(autoreverses: true),
                value: isPulsing
            )
            .onAppear {
                guard !reduceMotion else { return }
                isPulsing = true
            }
    }
}
