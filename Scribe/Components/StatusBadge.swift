import SwiftUI

struct StatusBadge: View {
    let online: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(online ? Color(nsColor: .systemGreen) : Color(nsColor: .systemRed))
                .frame(width: 8, height: 8)
            Text(online ? "Online" : "Offline")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}

struct RecordingBadge: View {
    let elapsed: TimeInterval

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color(nsColor: .systemRed))
                .frame(width: 8, height: 8)
                .modifier(PulseModifier())
            Text("Recording \(formattedTime)")
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(Color(nsColor: .systemRed))
        }
    }

    private var formattedTime: String {
        let m = Int(elapsed) / 60
        let s = Int(elapsed) % 60
        return String(format: "%d:%02d", m, s)
    }
}

#Preview {
    VStack(spacing: 12) {
        StatusBadge(online: true)
        StatusBadge(online: false)
        RecordingBadge(elapsed: 125)
    }
    .padding()
}
