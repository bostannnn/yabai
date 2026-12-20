import SwiftUI

extension AppFonts {
    /// Serve the same bundled variable face in the reader and its preview.
    package static var readerSansURL: URL? { Bundle.module.url(forResource: "Manrope", withExtension: "ttf") }
}

package enum LoopReaderTypography {
    package static let row = LoopControlType.style(15, 660, -0.3)
    package static let caption = LoopControlType.style(13, 690, -0.3)
    package static let value = LoopControlType.style(15, 850, -0.3)
    package static let sample = LoopReaderType.style(26, 34, 550, book: true)
    package static let fontPreview: CGFloat = 27
    package static let fontName: CGFloat = 19
    package static let fontRow: CGFloat = 49
    package static let sampleWidth: CGFloat = 46
    package static let sectionGap: CGFloat = 14
}

package struct LoopTypeSource: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let selected: Bool
    let action: () -> Void
    package init(_ label: String, selected: Bool, action: @escaping () -> Void) {
        self.label = label
        self.selected = selected
        self.action = action
    }

    package var body: some View {
        let color = selected ? colors.action : colors.muted
        AppCoverButton(label, action: action) {
            HStack(spacing: 8) {
                Circle().strokeBorder(color.opacity(selected || colors.highContrast ? 1 : 0.6), lineWidth: 1.4)
                    .frame(width: 17, height: 17)
                    .overlay { if selected { Circle().fill(color).frame(width: 10, height: 10) } }
                Text(label).loopText(LoopControlType.label)
            }.foregroundStyle(color).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
}

package struct LoopReaderSlider: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let valueLabel: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let steps: Int
    let step: (Int) -> Void

    package init(_ label: String, valueLabel: String, value: Binding<Double>, range: ClosedRange<Double>,
                 steps: Int, step: @escaping (Int) -> Void) {
        self.label = label
        self.valueLabel = valueLabel
        _value = value
        self.range = range
        self.steps = steps
        self.step = step
    }

    package var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(label).loopText(LoopReaderTypography.row)
                Spacer()
                Text(valueLabel).loopText(LoopReaderTypography.value).monospacedDigit().foregroundStyle(colors.action)
            }
            HStack(spacing: 6) {
                adjustment(-1, enabled: value > range.lowerBound)
                AppSlider(value: $value, label: label, valueRange: range, steps: steps)
                    .readerStyle(valueLabel: valueLabel)
                adjustment(1, enabled: value < range.upperBound)
            }
        }
    }

    private func adjustment(_ delta: Int, enabled: Bool) -> some View {
        AppCoverButton((delta > 0 ? "Increase " : "Decrease ") + label, action: { step(delta) }) {
            LoopGlyph(delta > 0 ? "plus" : "minusY", size: 16)
                .foregroundStyle(colors.action).frame(width: 32, height: 32)
                .background(colors.soft, in: Circle()).frame(width: 44, height: 44)
        }.disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha)
    }
}

package struct LoopPaperSample: View {
    @Environment(\.loopColors) private var colors
    let paper: ReaderPageColor
    let selected: Bool
    let action: () -> Void
    package init(_ paper: ReaderPageColor, selected: Bool, action: @escaping () -> Void) {
        self.paper = paper
        self.selected = selected
        self.action = action
    }

    package var body: some View {
        AppCoverButton(paper.label, action: action) {
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 5).fill(paper.colors.page.color)
                    .aspectRatio(0.75, contentMode: .fit)
                    .overlay { Text("Aa").font(LoopReaderTypography.sample.font).foregroundStyle(paper.colors.text.color) }
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(colors.hair) }
                    .overlay {
                        if selected { RoundedRectangle(cornerRadius: 8).strokeBorder(colors.action, lineWidth: 2).padding(-4) }
                    }
                    .padding(.horizontal, 3)
                Text(paper.label).loopText(LoopReaderTypography.caption)
                    .foregroundStyle(selected ? colors.action : colors.muted)
            }.frame(maxWidth: .infinity).padding(.vertical, 8)
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
}
