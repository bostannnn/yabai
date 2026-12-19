import SwiftUI

public enum AppSearchFieldDefaults {
    public static let height: CGFloat = 46
    public static let containerColor = AppColorToken.surfaceContainerHigh
    public static let dialogContainerColor = AppColorToken.surfaceContainerHighest
}
public struct AppSearchField<Trailing: View>: View {
    @Binding var query: String
    let placeholder: String; let label: String; let height: CGFloat; let containerColor: AppColorToken
    let autoFocus: Bool; let showActiveEdge: Bool; let showClear: Bool
    let onClick: (() -> Void)?; let onSearch: (() -> Void)?; let trailing: Trailing
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @FocusState private var focused: Bool
    public init(query: Binding<String>, placeholder: String, height: CGFloat = AppSearchFieldDefaults.height,
                containerColor: AppColorToken = AppSearchFieldDefaults.containerColor, autoFocus: Bool = false,
                contentDescription: String? = nil, onClick: (() -> Void)? = nil, onSearch: (() -> Void)? = nil,
                showActiveEdge: Bool = true, showClear: Bool = true,
                @ViewBuilder trailingContent: () -> Trailing = { EmptyView() }) {
        _query = query; self.placeholder = placeholder; self.height = height; self.containerColor = containerColor
        self.autoFocus = autoFocus; label = contentDescription ?? placeholder; self.onClick = onClick; self.onSearch = onSearch
        self.showActiveEdge = showActiveEdge; self.showClear = showClear; trailing = trailingContent()
    }
    public var body: some View {
        HStack(spacing: AppLayout.headingGap) {
            AppIcon(.Search, size: 20).foregroundStyle(query.isEmpty ? loop.muted : loop.action)
            Group {
                if let onClick {
                    Button(action: onClick) { Text(query.isEmpty ? placeholder : query).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }
                        .buttonStyle(.plain).accessibilityLabel(label).accessibilityValue(query)
                } else {
                    TextField("", text: $query, prompt: Text(placeholder).foregroundColor(loop.muted)).textFieldStyle(.plain).focused($focused).submitLabel(.search)
                        .accessibilityLabel(label).onSubmit { if let onSearch { onSearch() } else { focused = false } }
                }
            }.appTextStyle(LoopType.body.adjusted(size: 15, lineHeight: 20)).lineLimit(1)
            trailing
            if !query.isEmpty && showClear {
                AppIconButton(.Close, label: "Clear search", size: AppLayout.icon, iconSize: AppLayout.icon) { query = "" }
            }
        }.padding(.leading, AppLayout.searchLeadingInset).padding(.trailing, AppLayout.searchTrailingInset).frame(minHeight: height)
            .foregroundStyle(theme.colors[.onSurface].color).tint(loop.action)
            .background(containerColor == AppSearchFieldDefaults.containerColor ? loop.raised : theme.colors[containerColor].color,
                        in: Capsule())
            .overlay {
                let active = showActiveEdge && (focused || !query.isEmpty)
                if active || loop.highContrast {
                    Capsule().strokeBorder(active ? loop.action : loop.muted, lineWidth: AppLayout.hairline)
                        .allowsHitTesting(false)
                }
            }
            .onAppear { focused = autoFocus && onClick == nil }.onChange(of: autoFocus) { _, value in focused = value && onClick == nil }
    }
}
#Preview { KitPreview { AppSearchField(query: .constant(""), placeholder: "Search library"); AppSearchField(query: .constant("lantern"), placeholder: "Search library"); AppSearchField(query: .constant(""), placeholder: "Open search", onClick: {}) } }
