import SwiftUI

private struct SkeletonPhaseKey: EnvironmentKey {
    static let defaultValue: Double = 0
}

extension EnvironmentValues {
    var skeletonPhase: Double {
        get { self[SkeletonPhaseKey.self] }
        set { self[SkeletonPhaseKey.self] = newValue }
    }
}

struct SkeletonPhaseProvider: ViewModifier {
    @State private var phase: Double = 0

    func body(content: Content) -> some View {
        content
            .environment(\.skeletonPhase, phase)
            .onAppear {
                withAnimation(
                    .linear(duration: 1.5)
                    .repeatForever(autoreverses: false)
                ) {
                    phase = .pi * 2
                }
            }
    }
}
