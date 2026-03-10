import SwiftUI

struct AvatarView: View {
    let name: String
    var size: CGFloat = 32
    var image: NSImage? = nil

    var body: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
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
}

/// Overlapping stack of avatar circles (for meeting rows).
struct AvatarStack: View {
    let names: [String]
    var size: CGFloat = 24
    var maxVisible: Int = 3
    var imageForName: ((String) -> NSImage?)? = nil

    var body: some View {
        HStack(spacing: -(size * 0.3)) {
            ForEach(Array(names.prefix(maxVisible).enumerated()), id: \.offset) { _, name in
                AvatarView(name: name, size: size, image: imageForName?(name))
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
