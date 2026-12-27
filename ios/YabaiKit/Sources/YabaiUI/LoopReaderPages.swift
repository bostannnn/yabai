import SwiftUI

package enum LoopPageLayout {
    package static let tilePadding: CGFloat = 4
    package static let tileCorner: CGFloat = 9
    package static let pictureCorner: CGFloat = 5
    package static let ring: CGFloat = 2
    package static let labelGap: CGFloat = 3
    package static let stripGap: CGFloat = 8
    package static let stripSide: CGFloat = 6
    package static let stripTop: CGFloat = 9
    package static let stripFade: CGFloat = 22
    package static let thumbHeight: CGFloat = 66
    package static let spreadGap: CGFloat = 1
    package static let pickerGap: CGFloat = 10
    package static let pickerPadding: CGFloat = 18
    package static let pickerTop: CGFloat = 4
    package static let pickerColumns = 3
    package static let pictureAspect: CGFloat = 2 / 3
    package static let mapHeight: CGFloat = 30
    package static let mapAspect: ClosedRange<CGFloat> = 0.4...2
    package static let previewMargin: CGFloat = 8
    package static let number = LoopReaderType.style(12, 16, 690)
    package static let settingsLimit: CGFloat = 516
    package static let settingsFraction: CGFloat = 0.61
    package static let diagramHeight: CGFloat = 76
    package static let diagramSize = CGSize(width: 42, height: 34)
    package static let diagramScale = CGAffineTransform(scaleX: 42 / 46, y: 34 / 36)
    package static let diagramStroke = StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
}

package struct LoopPageTile<Picture: View>: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduced
    private let label: String
    private let selected: Bool
    private let action: () -> Void
    private let picture: Picture

    package init(_ label: String, selected: Bool, action: @escaping () -> Void, @ViewBuilder picture: () -> Picture) {
        self.label = label
        self.selected = selected
        self.action = action
        self.picture = picture()
    }

    package var body: some View {
        let shape = RoundedRectangle(cornerRadius: LoopPageLayout.tileCorner, style: .circular)
        AppCoverButton(label, action: action) {
            VStack(spacing: LoopPageLayout.labelGap) {
                picture.clipShape(RoundedRectangle(cornerRadius: LoopPageLayout.pictureCorner, style: .circular))
                Text(label).loopText(LoopPageLayout.number).monospacedDigit().lineLimit(1)
                    .foregroundStyle(colors.onBackground)
            }
            .padding(LoopPageLayout.tilePadding)
            .frame(minWidth: AppLayout.minimumTouch, minHeight: AppLayout.minimumTouch)
            .background {
                shape.fill(colors.wash)
                    .overlay { shape.strokeBorder(colors.action, lineWidth: LoopPageLayout.ring) }
                    .opacity(selected ? 1 : 0)
                    .animation(reduced ? nil : AppMotion.effects, value: selected)
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

package extension View {
    /// A real hit target behind the controls, including their gaps and the bar's padding.
    /// No gesture on the enclosing stack competes with the slider or covers the page between bars.
    func readerBarHitArea() -> some View {
        background {
            Color.clear.contentShape(Rectangle()).onTapGesture {}.accessibilityHidden(true)
        }
    }

    /// Vary the mask alone, so that reaching an end never replaces the scroll view.
    func loopEdgeFade(_ edges: Edge.Set, length: CGFloat) -> some View {
        mask {
            GeometryReader { proxy in
                let x = min(0.5, length / max(1, proxy.size.width))
                let y = min(0.5, length / max(1, proxy.size.height))
                LinearGradient(stops: [
                    .init(color: edges.contains(.leading) ? .clear : .black, location: 0),
                    .init(color: .black, location: x), .init(color: .black, location: 1 - x),
                    .init(color: edges.contains(.trailing) ? .clear : .black, location: 1)
                ], startPoint: .leading, endPoint: .trailing)
                .mask {
                    LinearGradient(stops: [
                        .init(color: edges.contains(.top) ? .clear : .black, location: 0),
                        .init(color: .black, location: y), .init(color: .black, location: 1 - y),
                        .init(color: edges.contains(.bottom) ? .clear : .black, location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
            }
        }
    }
}

package struct LoopReaderZoomMap: View {
    @Environment(\.loopColors) private var colors
    private let window: @MainActor () -> (aspect: CGFloat, visible: CGRect)

    package init(window: @escaping @MainActor () -> (aspect: CGFloat, visible: CGRect)) {
        self.window = window
    }

    package var body: some View {
        // Read the observable viewport here alone. The parent never reads pan offsets.
        let (aspect, visible) = window()
        let range = LoopPageLayout.mapAspect
        let height = LoopPageLayout.mapHeight
        let width = height * min(range.upperBound, max(range.lowerBound, aspect))
        Canvas { context, size in
            let h = min(size.height, size.width / aspect)
            let w = h * aspect
            let page = CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
            let part = visible.applying(CGAffineTransform(scaleX: w, y: h)).offsetBy(dx: page.minX, dy: page.minY)
            context.fill(Path(page), with: .color(colors.wash))
            context.stroke(Path(page), with: .color(colors.hair), lineWidth: AppLayout.hairline)
            context.fill(Path(part), with: .color(colors.action.opacity(0.35)))
            context.stroke(Path(part), with: .color(colors.action), lineWidth: AppLayout.hairline)
        }
        .frame(width: width, height: height)
    }
}

package struct LoopReaderZoomPillBody: View {
    @Environment(\.loopColors) private var colors
    private let position: String
    private let map: LoopReaderZoomMap
    private let onWholePage: () -> Void

    package init(position: String, map: LoopReaderZoomMap, onWholePage: @escaping () -> Void) {
        self.position = position
        self.map = map
        self.onWholePage = onWholePage
    }

    package var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: AppLayout.countGap) {
                map
                Text(position).loopText(LoopControlType.caption).monospacedDigit().lineLimit(2)
                    .foregroundStyle(colors.onBackground)
            }
            .padding(.horizontal, AppLayout.gridGap)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page " + position.replacingOccurrences(of: " / ", with: " of ", options: .literal) + ", zoomed in")
            colors.hair.frame(width: AppLayout.hairline, height: 22).accessibilityHidden(true)
            AppCoverButton("Whole page", action: onWholePage) {
                HStack(spacing: AppLayout.headingGap) {
                    LoopGlyph("collapse", size: 19)
                    Text("Whole page").loopText(LoopControlType.label.adjusted(weight: 690))
                }
                .foregroundStyle(colors.action)
                .padding(.horizontal, AppLayout.gridGap)
                .frame(minHeight: LoopReaderLayout.pillHeight)
            }
            .accessibilityIdentifier("reader-whole-page")
        }
        .modifier(LoopReaderMaterial(ground: colors.background, ink: colors.onBackground))
    }
}
