import SwiftUI

/// The Loop EPUB toolbar sits above the reading surface and never sizes it.
package enum LoopReaderLayout {
    package static let folio = LoopReaderType.style(12, 17, 520)
    package static let gutter: CGFloat = 14
    package static let safeOverlap: CGFloat = 15
    package static let barHeight: CGFloat = 56
    package static let headerOffset: CGFloat = 47
    package static let dockOffset: CGFloat = 22
    package static let pillHeight: CGFloat = 48
    package static let rowHeight: CGFloat = 53
}

/// Loop defines letter spacing in points. Keep it proportional under Dynamic Type.
enum LoopReaderType {
    static func style(_ size: CGFloat, _ height: CGFloat, _ weight: Int, tracking: CGFloat = -0.3,
                      book: Bool = false) -> AppTextStyle {
        AppTextStyle(size: size, lineHeight: height, weight: weight, letterSpacingEm: tracking / size,
                     family: book ? .book : .sans, group: "Loop")
    }
}

package struct LoopReaderBar<Content: View>: View {
    @Environment(\.loopColors) private var colors
    let content: Content

    package init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    package var body: some View {
        HStack(spacing: 6) { content }
            .foregroundStyle(colors.onBackground)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: LoopReaderLayout.barHeight)
            .modifier(LoopReaderMaterial(ground: colors.background, ink: colors.onBackground))
    }
}

package struct LoopReaderMaterial: ViewModifier {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    let ground, ink: Color

    package init(ground: Color, ink: Color) {
        self.ground = ground
        self.ink = ink
    }

    package func body(content: Content) -> some View {
        let solid = opaque || colors.highContrast || contrast == .increased
        let shape = RoundedRectangle(cornerRadius: 26, style: .circular)
        content
            .background {
                if !solid { shape.fill(.ultraThinMaterial) }
                shape.fill(ground.opacity(solid ? 1 : 0.88))
                shape.strokeBorder(ink.opacity(solid ? 0.6 : 0.15), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.07), radius: 13, y: 6)
    }
}

package struct LoopReaderAction: View {
    @Environment(\.loopColors) private var colors
    let icon, label, identifier: String
    let disc: Bool
    let action: () -> Void

    package init(_ icon: String, _ label: String, _ identifier: String, disc: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.identifier = identifier
        self.disc = disc
        self.action = action
    }

    package var body: some View {
        Button(action: action) {
            Group {
                if icon == "Aa" {
                    Text("Aa").appTextStyle(LoopReaderType.style(22, 26, 650, book: true))
                        .environment(\.appTypeScale, 1).lineLimit(1)
                } else {
                    LoopGlyph(icon, size: 21)
                }
            }
            .foregroundStyle(icon == "Aa" || icon == "check" ? colors.action : colors.onBackground)
            .frame(width: 44, height: 44)
            .background {
                if disc { Circle().fill(colors.onBackground.opacity(0.035)).frame(width: 36, height: 36) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

package struct LoopReaderHeading: View {
    @Environment(\.loopColors) private var colors
    let title: String
    let subtitle: String?
    package init(title: String, subtitle: String?) {
        self.title = title
        self.subtitle = subtitle
    }

    package var body: some View {
        VStack(spacing: 0) {
            Text(title).loopText(LoopReaderType.style(15, 21, 740))
            if let subtitle {
                Text(subtitle).loopText(LoopReaderType.style(12, 17, 510, tracking: -0.2))
                    .foregroundStyle(colors.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .lineLimit(1)
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, subtitle].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isHeader)
    }
}

package struct LoopReaderProgress: View {
    @Environment(\.loopColors) private var colors
    @State private var drag: Float?
    /// Half of the knob with its rim: 5 and twice 2.
    static let knobReach: CGFloat = 4.5
    /// Chapters nearer than this to the one before, or to an end of the track, get no tick: many of them would make a band.
    static let tickGap: CGFloat = 5
    let value: Float
    let marks: [Float]
    let reversed: Bool
    let percent, position: String
    let onPreview: (Float?) -> Void
    let onSelected: (Float) -> Void

    package init(value: Float, marks: [Float] = [], reversed: Bool, percent: String, position: String,
                 onPreview: @escaping (Float?) -> Void, onSelected: @escaping (Float) -> Void) {
        self.value = value
        self.marks = marks
        self.reversed = reversed
        self.percent = percent
        self.position = position
        self.onPreview = onPreview
        self.onSelected = onSelected
    }

    package var body: some View {
        HStack(spacing: 6) {
            Text(percent).loopText(LoopReaderType.style(13, 18, AppWeight.heading)).fixedSize()
            GeometryReader { proxy in
                let width = proxy.size.width
                let fraction = CGFloat(min(1, max(0, drag ?? value)))
                // The whole knob stays on the track, so it keeps its distance from the numbers at both ends.
                let along = Self.along(fraction, width)
                let x = reversed ? width - along : along
                let ticks = Self.ticks(marks, width: width)
                ZStack(alignment: reversed ? .trailing : .leading) {
                    Capsule().fill(colors.onBackground.opacity(colors.highContrast ? 0.45 : 0.15))
                    Capsule().fill(colors.action).frame(width: along)
                }
                .frame(height: 4)
                .overlay {
                    LoopChapterTicks(places: ticks.filter { $0 > along }, reversed: reversed)
                        .fill(colors.onBackground.opacity(colors.highContrast ? 0.8 : 0.4))
                    LoopChapterTicks(places: ticks.filter { $0 <= along }, reversed: reversed).fill(colors.action)
                }
                .frame(maxHeight: .infinity)
                .overlay(alignment: .leading) {
                    Capsule().fill(colors.action).frame(width: 5, height: 19)
                        .padding(2).background(colors.raised, in: Capsule())
                        .overlay { Capsule().stroke(colors.edge, lineWidth: 1) }
                        .offset(x: x - Self.knobReach)
                }
                .contentShape(Rectangle())
                .modifier(SliderScrub(changed: { drag = target($0, width) }, ended: {
                    drag = nil
                    onSelected(target($0, width))
                }, cancelled: { drag = nil }))
            }
            .frame(minWidth: 44).frame(height: 44)
            Text(position).loopText(LoopReaderType.style(13, 18, 520)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .monospacedDigit()
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: drag) { _, value in onPreview(value) }
        .onDisappear { onPreview(nil) }
    }

    func target(_ x: CGFloat, _ width: CGFloat) -> Float {
        let fraction = min(1, max(0, Float((x - Self.knobReach) / max(1, width - 2 * Self.knobReach))))
        return reversed ? 1 - fraction : fraction
    }

    static func along(_ fraction: CGFloat, _ width: CGFloat) -> CGFloat {
        knobReach + max(0, width - 2 * knobReach) * fraction
    }

    /// Where the chapters start, from the book's beginning. The knob stands on a tick when its chapter begins.
    static func ticks(_ marks: [Float], width: CGFloat) -> [CGFloat] {
        var last = along(0, width)
        return marks.map { along(CGFloat($0), width) }.sorted().filter { place in
            guard place - last >= tickGap, along(1, width) - place >= tickGap else { return false }
            last = place
            return true
        }
    }
}

/// Short lines across the track, a little taller than it is.
private struct LoopChapterTicks: Shape {
    static let size = CGSize(width: 1.5, height: 10)
    let places: [CGFloat]
    let reversed: Bool

    func path(in rect: CGRect) -> Path {
        Path { path in
            for place in places {
                let x = reversed ? rect.maxX - place : rect.minX + place
                path.addRoundedRect(in: CGRect(x: x - Self.size.width / 2, y: rect.midY - Self.size.height / 2,
                                               width: Self.size.width, height: Self.size.height),
                                    cornerSize: CGSize(width: Self.size.width / 2, height: Self.size.width / 2))
            }
        }
    }
}
