import SwiftUI

struct AnimatedNumber: View {
    let value: Int
    @State private var displayed: Int = 0

    var body: some View {
        Text("\(displayed)")
            .contentTransition(.numericText())
            .onAppear {
                withAnimation(.easeOut(duration: 0.6)) {
                    displayed = value
                }
            }
            .onChange(of: value) { _, newValue in
                withAnimation(.easeOut(duration: 0.4)) {
                    displayed = newValue
                }
            }
    }
}
