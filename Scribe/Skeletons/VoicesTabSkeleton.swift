import SwiftUI

struct VoicesTabSkeleton: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<4, id: \.self) { _ in
                HStack(spacing: 10) {
                    SkeletonCircle(size: 32)
                    VStack(alignment: .leading, spacing: 4) {
                        SkeletonRect(width: 120, height: 12)
                        SkeletonRect(width: 80, height: 10)
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                ListDivider()
            }
            Spacer()
        }
    }
}
