import SwiftUI

struct SkeletonRect: View {
    var width: CGFloat? = nil
    var height: CGFloat = 12
    @Environment(\.skeletonPhase) var phase

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(.quaternary)
            .frame(width: width, height: height)
            .opacity(0.4 + 0.3 * sin(phase))
    }
}

struct SkeletonCircle: View {
    var size: CGFloat = 32
    @Environment(\.skeletonPhase) var phase

    var body: some View {
        Circle()
            .fill(.quaternary)
            .frame(width: size, height: size)
            .opacity(0.4 + 0.3 * sin(phase))
    }
}
