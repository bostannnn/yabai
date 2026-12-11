import SwiftUI

@MainActor @Observable public final class AppSearchPanelState {
    public private(set) var isPresented = true
    public init() {}
    public func dismiss() { isPresented = false }
}
public enum AppSearchPanelDefaults {
    public static let maxWidth: CGFloat = 680 // Android compatibility; the phone fills its host.
    public static let fieldRowHeight: CGFloat = 64
    public static let fieldStartInset: CGFloat = 6
    public static let closeEndInset: CGFloat = 8
    public static let closeGap: CGFloat = 4
    public static let rowMargin: CGFloat = 8
    public static let rowPadding = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
    public static let listBottom: CGFloat = 8
}
/// Full-screen phone content. For the native searchable tab use `showsField: false`;
/// for this kit's bottom field use AppTabBar's `usesNativeSearchField: false`.
public struct AppSearchPanel<Results: View, Footer: View>: View {
    @Binding var query: String
    @State private var localState = AppSearchPanelState()
    @State private var initialQuery: String
    @Environment(\.appTheme) private var theme
    let autoFocus: Bool; let queryContentDescription: String?; let fieldIdentifier: String?; let scrollReset: Int; let onCancel: (() -> Void)?
    let placeholder: String; let onDismissRequest: () -> Void; let onSearch: (() -> Void)?
    let suppliedState: AppSearchPanelState?; let showsField: Bool; let results: Results; let footer: Footer
    public init(query: Binding<String>, placeholder: String, onDismissRequest: @escaping () -> Void,
                state: AppSearchPanelState? = nil, autoFocus: Bool = true, queryContentDescription: String? = nil, fieldIdentifier: String? = nil, scrollReset: Int = 0, onCancel: (() -> Void)? = nil, onSearch: (() -> Void)? = nil, showsField: Bool = true,
                @ViewBuilder content: () -> Results, @ViewBuilder footer: () -> Footer = { EmptyView() }) {
        self.autoFocus = autoFocus; self.queryContentDescription = queryContentDescription; self.fieldIdentifier = fieldIdentifier; self.scrollReset = scrollReset; self.onCancel = onCancel
        _query = query; _initialQuery = State(initialValue: query.wrappedValue); self.placeholder = placeholder
        self.onDismissRequest = onDismissRequest; suppliedState = state; self.onSearch = onSearch; self.showsField = showsField
        results = content(); self.footer = footer()
    }
    private var state: AppSearchPanelState { suppliedState ?? localState }
    public var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: 0).id("search-top")
                results
                if Footer.self != EmptyView.self { AppSheetDivider(); footer }
                Color.clear.frame(height: AppSearchPanelDefaults.listBottom)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.onChange(of: scrollReset) { _, _ in proxy.scrollTo("search-top", anchor: .top) }
        }.safeAreaInset(edge: .bottom, spacing: 0) {
            if showsField { fieldRow }
        }.background(theme.colors[.surfaceContainer].color)
            .onChange(of: state.isPresented) { _, visible in if !visible { onDismissRequest() } }
            .accessibilityAction(.escape, close)
            #if os(macOS)
            .onExitCommand(perform: close)
            #endif
    }
    /// Also used by static gallery snapshots because ImageRenderer cannot rasterize native scroll views.
    public var fieldRow: some View {
        AppSearchPanelFieldRow(query: $query, placeholder: placeholder, autoFocus: autoFocus, queryContentDescription: queryContentDescription, fieldIdentifier: fieldIdentifier, onSearch: onSearch, onClose: close)
    }
    private func close() { if let onCancel { onCancel() } else { query = initialQuery; state.dismiss() } }
}

public struct AppSearchPanelFieldRow: View {
    @Environment(\.appTheme) private var theme
    @Binding var query: String
    let autoFocus: Bool; let queryContentDescription: String?; let fieldIdentifier: String?
    let placeholder: String; let onSearch: (() -> Void)?; let onClose: () -> Void
    public init(query: Binding<String>, placeholder: String, autoFocus: Bool = true, queryContentDescription: String? = nil, fieldIdentifier: String? = nil, onSearch: (() -> Void)? = nil, onClose: @escaping () -> Void) {
        _query = query; self.autoFocus = autoFocus; self.queryContentDescription = queryContentDescription; self.fieldIdentifier = fieldIdentifier; self.placeholder = placeholder; self.onSearch = onSearch; self.onClose = onClose
    }
    public var body: some View {
        VStack(spacing: 0) {
            AppSheetDivider()
            HStack(spacing: AppSearchPanelDefaults.closeGap) {
                AppSearchField(query: $query, placeholder: placeholder, height: AppSearchPanelDefaults.fieldRowHeight,
                               containerColor: .surfaceContainer, autoFocus: autoFocus, contentDescription: queryContentDescription, onSearch: onSearch, showActiveEdge: false, showClear: false).accessibilityIdentifier(fieldIdentifier ?? "search-panel-field")
                AppIconButton(.Close, label: "Close search", action: onClose)
            }.padding(.leading, AppSearchPanelDefaults.fieldStartInset).padding(.trailing, AppSearchPanelDefaults.closeEndInset)
                .frame(height: AppSearchPanelDefaults.fieldRowHeight)
        }.background(theme.colors[.surfaceContainer].color)
    }
}
