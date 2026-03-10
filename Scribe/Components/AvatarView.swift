import SwiftUI

struct AvatarView: View {
    let name: String
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            Circle()
                .fill(AvatarColor.color(for: name).gradient)
            Text(AvatarColor.initials(for: name))
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

/// Overlapping stack of avatar circles (for meeting rows).
struct AvatarStack: View {
    let names: [String]
    var size: CGFloat = 24
    var maxVisible: Int = 3

    var body: some View {
        HStack(spacing: -(size * 0.3)) {
            ForEach(Array(names.prefix(maxVisible).enumerated()), id: \.offset) { _, name in
                AvatarView(name: name, size: size)
                    .overlay(Circle().stroke(.background, lineWidth: 2))
            }
            if names.count > maxVisible {
                ZStack {
                    Circle()
                        .fill(.secondary.opacity(0.3))
                    Text("+\(names.count - maxVisible)")
                        .font(.system(size: size * 0.35, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(width: size, height: size)
                .overlay(Circle().stroke(.background, lineWidth: 2))
            }
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        AvatarView(name: "Alice Johnson")
        AvatarView(name: "Bob Smith", size: 48)
        AvatarStack(names: ["Alice", "Bob", "Charlie", "Diana"])
    }
    .padding()
}
