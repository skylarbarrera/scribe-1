import SwiftUI

struct AnimatedNumber: View {
    let value: Int
    @State private var displayed: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text("\(displayed)")
            .contentTransition(.numericText())
            .onAppear {
                if reduceMotion {
                    displayed = value
                } else {
                    withAnimation(.easeOut(duration: 0.6)) {
                        displayed = value
                    }
                }
            }
            .onChange(of: value) { _, newValue in
                if reduceMotion {
                    displayed = newValue
                } else {
                    withAnimation(.easeOut(duration: 0.4)) {
                        displayed = newValue
                    }
                }
            }
    }
}
