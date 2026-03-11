import SwiftUI

struct StatusBadge: View {
    let online: Bool
    @State private var breathing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(online ? Color(nsColor: .systemGreen) : Color(nsColor: .systemRed))
                .frame(width: 8, height: 8)
                .opacity(online && !reduceMotion ? (breathing ? 1.0 : 0.6) : 1.0)
                .animation(
                    online && !reduceMotion
                        ? .easeInOut(duration: 2.0).repeatForever(autoreverses: true)
                        : nil,
                    value: breathing
                )
                .onAppear {
                    guard online, !reduceMotion else { return }
                    breathing = true
                }
                .onChange(of: online) { _, isOnline in
                    if isOnline && !reduceMotion {
                        breathing = true
                    } else {
                        breathing = false
                    }
                }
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
