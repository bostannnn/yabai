import SwiftUI

package struct LoopContentsBook: View {
    @Environment(\.loopColors) private var colors
    let title, position: String
    let cover: AnyView?
    package init(title: String, position: String, cover: AnyView?) {
        self.title = title
        self.position = position
        self.cover = cover
    }

    package var body: some View {
        HStack(spacing: 17) {
            if let cover {
                cover.frame(width: 63, height: 94.5)
                    .clipShape(RoundedRectangle(cornerRadius: 4)).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).loopText(LoopReaderType.style(28, 30, 560, tracking: -0.7, book: true), naturalHeight: true)
                    .lineLimit(2)
                if !position.isEmpty {
                    Text(position).loopText(LoopReaderType.style(14, 20, 510, tracking: -0.2))
                        .foregroundStyle(colors.muted)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 12).padding(.bottom, 20)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("epub-contents-book")
    }
}

package struct LoopContentsRow: View {
    @Environment(\.loopColors) private var colors
    let title: String
    let ordinal: String?
    let depth: Int
    let selected: Bool
    let action: () -> Void
    package init(title: String, ordinal: String?, depth: Int, selected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.ordinal = ordinal
        self.depth = depth
        self.selected = selected
        self.action = action
    }

    package var body: some View {
        Button(action: action) {
            HStack(spacing: 15) {
                Text(ordinal ?? "")
                    .loopText(LoopReaderType.style(14, 20, 510, tracking: -0.2)).monospacedDigit()
                    .foregroundStyle(selected ? colors.action : colors.muted)
                    .frame(minWidth: 38, alignment: .leading)
                Text(title).loopText(LoopReaderType.style(21, 25, selected ? 680 : 500, tracking: -0.4, book: true),
                                     naturalHeight: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, CGFloat(min(3, max(0, depth))) * 15)
                if selected { LoopGlyph("book", size: 19) }
            }
            .foregroundStyle(selected ? colors.action : colors.onBackground)
            .padding(.vertical, 10)
            .frame(minHeight: LoopReaderLayout.rowHeight)
            .overlay(alignment: .top) { colors.hair.frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
