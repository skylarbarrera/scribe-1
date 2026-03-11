import SwiftUI

struct StatBox: View {
    let title: String
    let value: String
    let icon: String

    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            if let intValue = Int(value) {
                AnimatedNumber(value: intValue)
                    .font(.title2.bold().monospacedDigit())
            } else {
                Text(value)
                    .font(.title2.bold())
            }
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .scaleEffect(isHovered ? 1.02 : 1.0)
        .hoverHighlight(cornerRadius: 8)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

#Preview {
    HStack {
        StatBox(title: "Voices", value: "5", icon: "person.wave.2")
        StatBox(title: "Meetings", value: "12", icon: "calendar")
    }
    .padding()
    .frame(width: 300)
}
