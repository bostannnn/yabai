import SwiftUI

@MainActor @Observable public final class AppSearchPanelState {
    public private(set) var isPresented = true
    public init() {}
    public func dismiss() { isPresented = false }
}
public enum AppSearchPanelDefaults {
    public static let maxWidth: CGFloat = 680 // Android compatibility; the phone fills its host.
    public static let rowMargin: CGFloat = 8
    public static let rowPadding = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
    public static let resultTitle = LoopType.title.adjusted(size: 22, lineHeight: 26)
    public static let resultArrow: CGFloat = 15
    public static let recentTitle = LoopControlType.style(14, AppWeight.strong, -0.3).adjusted(lineHeight: 17)
    public static let recentLine = DesignTokens.Typography.labelMedium.adjusted(size: 13, lineHeight: 17)
    public static let listBottom: CGFloat = 8
    public static let prompt = "Title, author or tag"
}
/// Full-screen phone content. For the native searchable tab use `showsField: false`;
/// for the scoped search header use AppTabBar's `usesNativeSearchField: false`.
public struct AppSearchPanel<Results: View, Footer: View>: View {
    @Binding var query: String
    @State private var localState = AppSearchPanelState()
    @State private var initialQuery: String
    @Environment(\.loopColors) private var loop
    let autoFocus: Bool; let queryContentDescription: String?; let fieldIdentifier: String?; let scrollReset: Int; let onCancel: (() -> Void)?
    let placeholder, prompt: String; let onDismissRequest: () -> Void; let onSearch: (() -> Void)?
    let suppliedState: AppSearchPanelState?; let showsField: Bool; let results: Results; let footer: Footer
    public init(query: Binding<String>, placeholder: String, prompt: String = AppSearchPanelDefaults.prompt, onDismissRequest: @escaping () -> Void,
                state: AppSearchPanelState? = nil, autoFocus: Bool = true, queryContentDescription: String? = nil, fieldIdentifier: String? = nil, scrollReset: Int = 0, onCancel: (() -> Void)? = nil, onSearch: (() -> Void)? = nil, showsField: Bool = true,
                @ViewBuilder content: () -> Results, @ViewBuilder footer: () -> Footer = { EmptyView() }) {
        self.autoFocus = autoFocus; self.queryContentDescription = queryContentDescription; self.fieldIdentifier = fieldIdentifier; self.scrollReset = scrollReset; self.onCancel = onCancel
        _query = query; _initialQuery = State(initialValue: query.wrappedValue); self.placeholder = placeholder; self.prompt = prompt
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
        }
        #if os(iOS)
        .scrollDismissesKeyboard(.immediately)
        #endif
        .onChange(of: scrollReset) { _, _ in proxy.scrollTo("search-top", anchor: .top) }
        }.safeAreaInset(edge: .top, spacing: 0) {
            if showsField { fieldRow }
        }.background(loop.background)
            .onChange(of: state.isPresented) { _, visible in if !visible { onDismissRequest() } }
            .accessibilityAction(.escape, close)
            #if os(macOS)
            .onExitCommand(perform: close)
            #endif
    }
    /// Also used by static gallery snapshots because ImageRenderer cannot rasterize native scroll views.
    public var fieldRow: some View {
        AppSearchPanelFieldRow(query: $query, placeholder: placeholder, prompt: prompt, autoFocus: autoFocus, queryContentDescription: queryContentDescription, fieldIdentifier: fieldIdentifier, onSearch: onSearch, onClose: close)
    }
    private func close() { if let onCancel { onCancel() } else { query = initialQuery; state.dismiss() } }
}

public struct AppSearchPanelFieldRow: View {
    @Environment(\.loopColors) private var loop
    @Binding var query: String
    let autoFocus: Bool; let queryContentDescription: String?; let fieldIdentifier: String?
    let placeholder, prompt: String; let onSearch: (() -> Void)?; let onClose: () -> Void
    public init(query: Binding<String>, placeholder: String, prompt: String = AppSearchPanelDefaults.prompt, autoFocus: Bool = true, queryContentDescription: String? = nil, fieldIdentifier: String? = nil, onSearch: (() -> Void)? = nil, onClose: @escaping () -> Void) {
        _query = query; self.autoFocus = autoFocus; self.queryContentDescription = queryContentDescription; self.fieldIdentifier = fieldIdentifier; self.placeholder = placeholder; self.prompt = prompt; self.onSearch = onSearch; self.onClose = onClose
    }
    public var body: some View {
        VStack(spacing: 0) {
            AppPanelHeader(placeholder, onClose: onClose, closeContentDescription: "Close search")
            AppSearchField(query: $query, placeholder: prompt, autoFocus: autoFocus,
                           contentDescription: queryContentDescription ?? placeholder,
                           onSearch: onSearch, showActiveEdge: false)
                .accessibilityIdentifier(fieldIdentifier ?? "search-panel-field")
                .padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.headingGap)
        }.background(loop.background)
    }
}
