import SwiftUI
import YabaiUI

func readerPickerStart(_ current: Int, _ columns: Int) -> Int {
    guard columns > 0, current >= columns else { return 0 }
    return (current / columns - 1) * columns
}

func readerPickerTrim(_ row: CGFloat, _ available: CGFloat) -> CGFloat {
    let gap = LoopPageLayout.pickerGap
    return max(0, min(row + gap, row * 2 + gap - available))
}

package struct ReaderPagesPanel<ID: Hashable, Picture: View>: View {
    @Environment(\.loopColors) private var colors
    @State private var pending: Int?
    private let isOpen: Bool
    private let ids: [ID]
    private let selectedPages: Set<Int>
    private let rightToLeft: Bool
    private let slot: ReaderPanelSlot
    private let footer, identifier, currentIdentifier: String
    private let onDismiss: () -> Void
    private let onSelect: (Int) -> Void
    private let picture: (Int) -> Picture

    package init(isOpen: Bool, ids: [ID], selectedPages: Set<Int>, rightToLeft: Bool, slot: ReaderPanelSlot,
                 footer: String, identifier: String, currentIdentifier: String, onDismiss: @escaping () -> Void,
                 onSelect: @escaping (Int) -> Void, @ViewBuilder picture: @escaping (Int) -> Picture) {
        self.isOpen = isOpen
        self.ids = ids
        self.selectedPages = selectedPages
        self.rightToLeft = rightToLeft
        self.slot = slot
        self.footer = footer
        self.identifier = identifier
        self.currentIdentifier = currentIdentifier
        self.onDismiss = onDismiss
        self.onSelect = onSelect
        self.picture = picture
    }

    package var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.width > (slot.windowHeight ?? proxy.size.height)
            ReaderPanel(visible: isOpen, placement: side ? .end : .start, width: ReaderChromeDefaults.contentsWidth,
                        slot: slot, onDismissRequest: onDismiss, testTag: identifier, height: .contents) {
                AppPanelHeader("Pages", subtitle: ids.count == 1 ? "1 page" : "\(ids.count) pages",
                               onBack: onDismiss, onClose: onDismiss, backContentDescription: "Back to reader",
                               closeIdentifier: identifier + "-close", backIdentifier: identifier + "-back")
                GeometryReader { area in
                    ReaderPickerGrid(size: area.size, ids: ids, selectedPages: selectedPages,
                                     rightToLeft: rightToLeft, currentIdentifier: currentIdentifier,
                                     onSelect: { page in
                        guard pending == nil else { return }
                        pending = page
                        onDismiss()
                    }, picture: picture)
                }
                .onDisappear {
                    // The sheet removes its content after the dismissal transition.
                    if let page = pending {
                        pending = nil
                        onSelect(page)
                    }
                }
                if !side {
                    Text(footer).loopText(LoopControlType.caption).foregroundStyle(colors.muted)
                        .lineLimit(1).padding(.vertical, AppLayout.headingGap)
                }
            }
        }
    }
}

private struct ReaderPickerGrid<ID: Hashable, Picture: View>: View {
    @ScaledMetric(relativeTo: .body) private var labelHeight = LoopPageLayout.number.lineHeight
    let size: CGSize
    let ids: [ID]
    let selectedPages: Set<Int>
    let rightToLeft: Bool
    let currentIdentifier: String
    let onSelect: (Int) -> Void
    let picture: (Int) -> Picture

    private var initialY: CGFloat {
        let columns = LoopPageLayout.pickerColumns
        let current = selectedPages.filter { ids.indices.contains($0) }.min() ?? 0
        guard current >= columns else { return 0 }
        let gap = LoopPageLayout.pickerGap
        let inset = LoopPageLayout.tilePadding * 2
        let cell = (size.width - 2 * LoopPageLayout.pickerPadding - CGFloat(columns - 1) * gap) / CGFloat(columns)
        let row = max(0, cell - inset) / LoopPageLayout.pictureAspect + inset + LoopPageLayout.labelGap + labelHeight
        let available = size.height - LoopPageLayout.pickerTop - LoopPageLayout.stripFade
        let start = readerPickerStart(current, columns) / columns
        return CGFloat(start) * (row + gap) + readerPickerTrim(row, available)
    }

    var body: some View {
        PickerScroll(initialY: initialY) {
            let column = GridItem(.flexible(), spacing: LoopPageLayout.pickerGap)
            LazyVGrid(columns: Array(repeating: column, count: LoopPageLayout.pickerColumns), spacing: LoopPageLayout.pickerGap) {
                ForEach(ids.enumerated(), id: \.element) { index, _ in
                    let selected = selectedPages.contains(index)
                    let tile = LoopPageTile(String(index + 1), selected: selected, action: { onSelect(index) }) {
                        Rectangle().hidden().aspectRatio(LoopPageLayout.pictureAspect, contentMode: .fit)
                            .overlay { picture(index) }
                    }
                    .accessibilityLabel("Go to page \(index + 1)")
                    .environment(\.layoutDirection, .leftToRight)
                    if selected { tile.accessibilityIdentifier(currentIdentifier) } else { tile }
                }
            }
            .padding(.horizontal, LoopPageLayout.pickerPadding)
            .padding(.top, LoopPageLayout.pickerTop)
            .padding(.bottom, LoopPageLayout.pickerPadding)
            .environment(\.layoutDirection, rightToLeft ? .rightToLeft : .leftToRight)
        }
        .id(size.width)
    }
}

private struct PickerScroll<Content: View>: View {
    @State private var position: ScrollPosition
    @State private var more = false
    let content: Content

    init(initialY: CGFloat, @ViewBuilder content: () -> Content) {
        var start = ScrollPosition(edge: .top)
        start.scrollTo(y: initialY)
        _position = State(initialValue: start)
        self.content = content()
    }

    var body: some View {
        ScrollView {
            content
        }
        .scrollPosition($position)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) { $0.visibleRect.maxY < $0.contentSize.height }
            action: { _, value in more = value }
        .appSheetScrollContent()
        .loopEdgeFade(more ? .bottom : [], length: LoopPageLayout.stripFade)
    }
}
