import SwiftUI
import YabaiUI
struct EpubChapterPagesLeft: View {
    let pagesLeft: Int; let short: Bool; let color: AppRGBA; let height: CGFloat; let isRightToLeft: Bool
    var body: some View {
        Text(epubChapterPagesLeftLabel(pagesLeft, short: short)).appTextStyle(DesignTokens.Typography.labelMedium)
            .monospacedDigit().foregroundStyle(color.color).lineLimit(1)
            .frame(maxWidth: .infinity, alignment: isRightToLeft ? .leading : .trailing).frame(height: height)
            .padding(.horizontal, CGFloat(EpubPageHeadSideInset))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityLabel(epubChapterPagesLeftDescription(pagesLeft)).accessibilityIdentifier(EpubChapterPagesLeftTag)
    }
}
