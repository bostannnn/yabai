import SwiftUI

extension AppLayout {
    static let menuArrowSize: CGFloat = 16
    static let choiceMenuMinWidth: CGFloat = 214
    static let choiceMenuMaxWidth: CGFloat = 320
    static let choiceRowRadius: CGFloat = 14
    static let choiceRowInset: CGFloat = 14
    static let choiceGap: CGFloat = 7
    static let choiceDisabled = 0.4
}

public struct LoopMenuChoice {
    let title: String
    let count: String?
    let selected, enabled, divider: Bool
    let identifier: String
    let action: () -> Void

    public init(_ title: String, count: String?, selected: Bool, enabled: Bool = true,
                divider: Bool = false, identifier: String, action: @escaping () -> Void) {
        self.title = title
        self.count = count
        self.selected = selected
        self.enabled = enabled
        self.divider = divider
        self.identifier = identifier
        self.action = action
    }
}

public struct LoopMenu<Label: View>: View {
    @Binding private var isPresented: Bool
    private let choices: [LoopMenuChoice]
    private let label: Label

    public init(isPresented: Binding<Bool>, choices: [LoopMenuChoice], @ViewBuilder label: () -> Label) {
        _isPresented = isPresented
        self.choices = choices
        self.label = label()
    }

    public var body: some View {
        label.kitMenuPopover(isPresented: $isPresented, background: LoopMenuGround()) {
            LoopMenuRows(choices: choices) { isPresented = false }
                .appDynamicType()
        }
    }
}

struct LoopMenuGround: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.appTheme) private var theme
    @Environment(\.colorSchemeContrast) private var contrast
    var body: some View {
        let depth = LoopSurfaceDepth(colors: colors, oled: theme.id == .oled,
                                     increasedContrast: contrast == .increased, readerPhone: false)
        (theme.id == .oled ? colors.surfaceContainer : colors.raised)
            .overlay {
                // The edge follows the corners the system gives the popover, which clips its outer half.
                if depth.flat {
                    ConcentricRectangle(corners: .concentric, isUniform: true)
                        .stroke(depth.edge, lineWidth: AppLayout.hairline * 2)
                }
            }
    }
}

struct LoopMenuRows: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.appTypeScale) private var scale
    let choices: [LoopMenuChoice]
    let dismiss: () -> Void

    var body: some View {
        VStack(spacing: .zero) {
            ForEach(Array(choices.enumerated()), id: \.offset) { _, choice in
                if choice.divider {
                    Rectangle().fill(colors.hair).frame(height: AppLayout.hairline)
                        .padding(.horizontal, AppLayout.choiceRowInset).padding(.vertical, AppLayout.headingGap)
                }
                row(choice)
            }
        }
        .padding(AppLayout.headingGap)
        .frame(minWidth: AppLayout.choiceMenuMinWidth, maxWidth: AppLayout.choiceMenuMaxWidth)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func row(_ choice: LoopMenuChoice) -> some View {
        Button {
            dismiss()
            if !choice.selected { choice.action() }
        } label: {
            HStack(spacing: AppLayout.choiceGap) {
                HStack(alignment: .firstTextBaseline, spacing: AppLayout.choiceGap) {
                    Text(choice.title).appTextStyle(LoopType.body.adjusted(size: 15, lineHeight: 20, weight: 680))
                        .foregroundStyle(colors.onBackground).multilineTextAlignment(.leading)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    if let count = choice.count {
                        Text(count).appTextStyle(LoopType.caption.adjusted(lineHeight: 20, weight: AppWeight.caption))
                            .monospacedDigit().foregroundStyle(colors.muted).lineLimit(1).layoutPriority(1)
                    }
                }
                Spacer(minLength: .zero)
                AppIcon(.Check, size: AppLayout.smallIcon).foregroundStyle(colors.action)
                    .opacity(choice.selected ? 1 : 0).accessibilityHidden(true)
            }
            .padding(.horizontal, AppLayout.choiceRowInset).padding(.vertical, AppLayout.smallGap * scale)
            .frame(minHeight: AppLayout.iconTouchSize).contentShape(Rectangle())
        }
        .buttonStyle(ChoicePress())
        .disabled(!choice.enabled).opacity(choice.enabled ? 1 : AppLayout.choiceDisabled)
        .accessibilityLabel(choice.title).accessibilityValue(choice.count ?? "")
        .accessibilityAddTraits(choice.selected ? .isSelected : [])
        .accessibilityIdentifier(choice.identifier)
    }

    private struct ChoicePress: ButtonStyle {
        @Environment(\.loopColors) private var colors
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.background(configuration.isPressed ? colors.wash : .clear,
                                           in: RoundedRectangle(cornerRadius: AppLayout.choiceRowRadius))
        }
    }
}
