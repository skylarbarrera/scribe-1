import SwiftUI

struct StaggeredEntrance: ViewModifier {
    let index: Int
    let total: Int
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared || reduceMotion ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 8)
            .onAppear {
                guard !reduceMotion else { appeared = true; return }
                withAnimation(.easeOut(duration: 0.3).delay(Double(min(index, 8)) * 0.04)) {
                    appeared = true
                }
            }
    }
}

extension View {
    func staggeredEntrance(index: Int, total: Int) -> some View {
        modifier(StaggeredEntrance(index: index, total: total))
    }
}
