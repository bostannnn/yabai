import SwiftUI

package struct LoopContentsPanel<Content: View>: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @GestureState private var pull: CGFloat = 0
    let visible: Bool
    let identifier, closeIdentifier: String
    let height: CGFloat
    let dismiss: () -> Void
    let content: Content

    package init(visible: Bool, identifier: String, height: CGFloat, dismiss: @escaping () -> Void,
                 @ViewBuilder content: () -> Content) {
        self.visible = visible
        self.identifier = identifier
        self.closeIdentifier = identifier + "-close"
        self.height = height
        self.dismiss = dismiss
        self.content = content()
    }

    package var body: some View {
        GeometryReader { proxy in
            if visible {
                let landscape = proxy.size.width > proxy.size.height
                let sidePanel = landscape || proxy.size.width >= 650
                let sheetHeight = min(proxy.size.height, sidePanel ? max(height, proxy.size.height - 44) : height)
                let shape = UnevenRoundedRectangle(
                    topLeadingRadius: 34, bottomLeadingRadius: sidePanel ? 34 : 0,
                    bottomTrailingRadius: sidePanel ? 34 : 0, topTrailingRadius: 34, style: .circular)
                ZStack(alignment: sidePanel ? .leading : .bottom) {
                    LoopColors.rgb(0x080713).opacity(opaque ? 0.8 : 0.4)
                        .ignoresSafeArea().onTapGesture(perform: dismiss).accessibilityHidden(true)
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            Capsule().fill(colors.onBackground.opacity(0.22))
                                .frame(width: 38, height: 4).padding(.top, 9)
                            HStack(spacing: 6) {
                                LoopReaderAction("left", "Back to reader", identifier + "-back", disc: true, action: dismiss)
                                Text("Contents").loopText(LoopReaderType.style(21, 28, 780, tracking: -0.8))
                                    .accessibilityAddTraits(.isHeader)
                                Spacer(minLength: 0)
                                LoopReaderAction("close", "Close", closeIdentifier, disc: true, action: dismiss)
                            }.frame(minHeight: 62)
                        }
                        .contentShape(Rectangle())
                        .simultaneousGesture(DragGesture().updating($pull) { value, drag, _ in
                            drag = max(0, value.translation.height)
                        }.onEnded { value in
                            if value.translation.height > 64 || value.predictedEndTranslation.height > 150 { dismiss() }
                        })
                        content
                    }
                    .foregroundStyle(colors.onBackground)
                    .padding(.horizontal, 22)
                    .frame(maxWidth: sidePanel ? min(430, proxy.size.width - 44) : .infinity)
                    .frame(height: sheetHeight, alignment: .top)
                    .background {
                        colors.background
                        LinearGradient(colors: [colors.raised.opacity(0.7), colors.background.opacity(0)],
                                       startPoint: .topLeading, endPoint: .center)
                    }
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(colors.hair, lineWidth: 1).allowsHitTesting(false) }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(identifier)
                    .accessibilityAddTraits(.isModal)
                    .accessibilityAction(.escape, dismiss)
                    .onKeyPress(.escape) { dismiss(); return .handled }
                    .offset(y: reduceMotion ? 0 : pull)
                    .padding(.leading, sidePanel ? 22 : 0)
                    .transition(reduceMotion ? .opacity : .move(edge: sidePanel ? .leading : .bottom))
                }
            }
        }
        .animation(reduceMotion ? nil : AppMotion.spatial, value: visible)
    }
}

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
