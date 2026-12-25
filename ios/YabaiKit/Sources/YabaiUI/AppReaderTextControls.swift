import SwiftUI

/// Text-reader choices share the reader palette, typography and touch sizes.
public struct AppReaderChoiceRow<Label: View>: View {
    @Environment(\.loopColors) private var loop
    let selected: Bool; let finished: Bool; let value: String?; let indent: CGFloat
    let action: () -> Void; let label: Label
    @Environment(\.appTheme) private var theme
    public init(selected: Bool = false, finished: Bool = false, value: String? = nil, indent: CGFloat = 0,
                action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.selected = selected; self.finished = finished; self.value = value; self.indent = indent
        self.action = action; self.label = label()
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: AppLayout.actionGap) {
                label.frame(maxWidth: .infinity, alignment: .leading)
                if finished { AppIcon(.Check, size: AppLayout.smallIcon).accessibilityLabel("Read") }
                if let value { Text(value).appTextStyle(DesignTokens.Typography.labelMedium).monospacedDigit().frame(minWidth: 32, alignment: .trailing) }
            }.padding(.leading, AppLayout.actionGap + indent).padding(.trailing, AppLayout.actionGap)
                .padding(.vertical, 6).frame(minHeight: 48).contentShape(Capsule())
                .foregroundStyle(selected ? loop.onWash : theme.colors[finished ? .onSurfaceVariant : .onSurface].color)
                .background(selected ? loop.wash : Color.clear, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
public struct AppReaderColorSwatch: View {
    @Environment(\.loopColors) private var colors
    let title: String; let selected: Bool; let page: Color; let text: Color; let font: Font; let action: () -> Void
    @Environment(\.appTheme) private var theme
    public init(title: String, selected: Bool, page: Color, text: Color, font: Font, action: @escaping () -> Void) {
        self.title = title; self.selected = selected; self.page = page; self.text = text; self.font = font; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text("Aa").font(font).foregroundStyle(text).frame(maxWidth: .infinity).frame(height: selected ? 36 : 44)
                    .background(page, in: RoundedRectangle(cornerRadius: 12))
                    .overlay { RoundedRectangle(cornerRadius: 12).stroke(theme.colors.outlineVariant.color.opacity(0.6), lineWidth: 1) }
                    .padding(selected ? 4 : 0)
                    .overlay { RoundedRectangle(cornerRadius: 16).stroke(colors.action.opacity(selected ? 1 : 0), lineWidth: 2) }
                Text(title).loopText(LoopType.caption).lineLimit(2).minimumScaleFactor(0.85)
            }.frame(maxWidth: .infinity)
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
/// Native fallback faces for book text, distinct from the kit's interface type.
public enum AppReaderFont {
    public static func serif(size: CGFloat) -> Font { .system(size: size, design: .serif) }
    public static func sans(size: CGFloat) -> Font { .system(size: size) }
    public static func monospace(size: CGFloat) -> Font { .system(size: size, design: .monospaced) }
}
