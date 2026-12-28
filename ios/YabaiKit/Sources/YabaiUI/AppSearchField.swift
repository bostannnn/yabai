import SwiftUI

public enum AppSearchFieldDefaults {
    public static let height: CGFloat = 46
    public static let containerColor = AppColorToken.surfaceContainerHigh
    public static let dialogContainerColor = AppColorToken.surfaceContainerHighest
}
public struct AppSearchField<Trailing: View>: View {
    @Binding var query: String
    let compactPlaceholder: String?
    let placeholder: String; let label: String; let height: CGFloat; let containerColor: AppColorToken
    let focus: Binding<Bool>?
    let autoFocus: Bool; let showActiveEdge: Bool; let showClear: Bool
    let onClick: (() -> Void)?; let onSearch: (() -> Void)?; let trailing: Trailing
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool
    public init(query: Binding<String>, placeholder: String, compactPlaceholder: String? = nil, height: CGFloat = AppSearchFieldDefaults.height,
                containerColor: AppColorToken = AppSearchFieldDefaults.containerColor, autoFocus: Bool = false,
                contentDescription: String? = nil, focus: Binding<Bool>? = nil, onClick: (() -> Void)? = nil, onSearch: (() -> Void)? = nil,
                showActiveEdge: Bool = true, showClear: Bool = true,
                @ViewBuilder trailingContent: () -> Trailing = { EmptyView() }) {
        self.compactPlaceholder = compactPlaceholder
        _query = query; self.placeholder = placeholder; self.height = height; self.containerColor = containerColor
        self.focus = focus
        self.autoFocus = autoFocus; label = contentDescription ?? placeholder; self.onClick = onClick; self.onSearch = onSearch
        self.showActiveEdge = showActiveEdge; self.showClear = showClear; trailing = trailingContent()
    }
    public var body: some View {
        HStack(spacing: 11) {
            LoopGlyph("search", size: 19).foregroundStyle(query.isEmpty ? loop.muted : loop.action)
            Group {
                if let onClick {
                    Button(action: onClick) { Text(query.isEmpty ? placeholder : query).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }
                        .buttonStyle(.plain).accessibilityLabel(label).accessibilityValue(query)
                } else {
                    TextField("", text: $query).textFieldStyle(.plain).focused($focused).submitLabel(.search).autocorrectionDisabled()
                        .overlay(alignment: .leading) {
                            if query.isEmpty {
                                ViewThatFits(in: .horizontal) {
                                    Text(placeholder).fixedSize()
                                    if let compactPlaceholder { Text(compactPlaceholder).fixedSize() }
                                    Text("Search")
                                }
                                .foregroundStyle(loop.muted).allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .accessibilityLabel(label).onSubmit { if let onSearch { onSearch() } else { focused = false } }
                }
            }.loopText(LoopControlType.hint, naturalHeight: true).lineLimit(1)
                .padding(.vertical, AppLayout.headingGap)
            trailing
            if !query.isEmpty && showClear {
                AppIconButton(.Close, label: "Clear search", size: AppLayout.icon, iconSize: AppLayout.icon) { query = "" }
            }
        }.padding(.leading, 16).padding(.trailing, 14).frame(minHeight: height)
            .foregroundStyle(theme.colors[.onSurface].color).tint(loop.action)
            .background(containerColor == AppSearchFieldDefaults.containerColor ? loop.soft : theme.colors[containerColor].color,
                        in: Capsule())
            .overlay {
                let active = showActiveEdge && (focused || !query.isEmpty)
                if active || loop.highContrast {
                    Capsule().strokeBorder(active ? loop.edge : loop.muted, lineWidth: 1.5)
                        .allowsHitTesting(false)
                }
            }
            // The text line is much smaller than the field: the icon and the edges take the keyboard up too.
            .contentShape(Capsule())
            .onTapGesture { if let onClick { onClick() } else if enabled { focused = true } }
            .onAppear { focused = enabled && (focus?.wrappedValue ?? autoFocus) && onClick == nil }
            .onChange(of: focus?.wrappedValue) { _, value in if let value, value != focused { focused = enabled && value } }
            .onChange(of: focused) { _, value in if focus?.wrappedValue != value { focus?.wrappedValue = value } }
            .onChange(of: autoFocus) { _, value in focused = enabled && value && onClick == nil }
            .onChange(of: enabled) { _, value in if !value { focused = false } }
    }
}
#Preview { KitPreview { AppSearchField(query: .constant(""), placeholder: "Search library"); AppSearchField(query: .constant("lantern"), placeholder: "Search library"); AppSearchField(query: .constant(""), placeholder: "Open search", onClick: {}) } }
