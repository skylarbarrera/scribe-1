import SwiftUI

struct AccountTabSkeleton: View {
    var body: some View {
        VStack(spacing: 16) {
            // Profile header
            VStack(spacing: 8) {
                SkeletonCircle(size: 56)
                SkeletonRect(width: 100, height: 14)
                SkeletonRect(width: 140, height: 10)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)

            // Stats
            HStack(spacing: 8) {
                SkeletonRect(height: 64)
                SkeletonRect(height: 64)
            }

            // Settings
            VStack(alignment: .leading, spacing: 8) {
                SkeletonRect(width: 60, height: 12)
                SkeletonRect(height: 40)
            }

            Spacer()
        }
        .padding(.horizontal, 12)
    }
}
