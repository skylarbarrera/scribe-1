import SwiftUI

struct MeetingsTabSkeleton: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(spacing: 10) {
                    HStack(spacing: -6) {
                        SkeletonCircle(size: 24)
                        SkeletonCircle(size: 24)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        SkeletonRect(width: 140, height: 12)
                        SkeletonRect(width: 90, height: 10)
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                ListDivider()
            }
        }
    }
}
