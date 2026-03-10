import SwiftUI

struct ListDivider: View {
    var leadingInset: CGFloat = 52

    var body: some View {
        Rectangle()
            .fill(.separator.opacity(0.5))
            .frame(height: 0.5)
            .padding(.leading, leadingInset)
    }
}
