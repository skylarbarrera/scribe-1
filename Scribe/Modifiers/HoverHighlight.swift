import SwiftUI

struct HoverHighlight: ViewModifier {
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var cornerRadius: CGFloat = 6
    var scale: CGFloat? = nil

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(isHovered ? Color.primary.opacity(0.06) : .clear)
            )
            .scaleEffect(isHovered ? (scale ?? 1.0) : 1.0)
            .onHover { hovering in
                isHovered = hovering
                if hovering {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isHovered)
    }
}

extension View {
    func hoverHighlight(cornerRadius: CGFloat = 6, scale: CGFloat? = nil) -> some View {
        modifier(HoverHighlight(cornerRadius: cornerRadius, scale: scale))
    }

    func handCursorOnHover() -> some View {
        self.onHover { hovering in
            if hovering { NSCursor.pointingHand.push() }
            else { NSCursor.pop() }
        }
    }
}
