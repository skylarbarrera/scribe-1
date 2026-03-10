import SwiftUI

struct StatusBadge: View {
    let online: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(online ? .green : .red)
                .frame(width: 8, height: 8)
            Text(online ? "Server Online" : "Server Offline")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct RecordingBadge: View {
    let elapsed: TimeInterval

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(.red)
                .frame(width: 8, height: 8)
                .opacity(elapsed.truncatingRemainder(dividingBy: 2) < 1 ? 1 : 0.3)
                .animation(.easeInOut(duration: 0.5), value: elapsed)
            Text("Recording \(formattedTime)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.red)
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
