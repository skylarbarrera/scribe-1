import SwiftUI

struct FadingScrollView<Content: View>: View {
    let fadeHeight: CGFloat
    @ViewBuilder let content: () -> Content

    init(fadeHeight: CGFloat = 12, @ViewBuilder content: @escaping () -> Content) {
        self.fadeHeight = fadeHeight
        self.content = content
    }

    var body: some View {
        ScrollView {
            content()
        }
        .mask(
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: fadeHeight)
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: fadeHeight)
            }
        )
    }
}
