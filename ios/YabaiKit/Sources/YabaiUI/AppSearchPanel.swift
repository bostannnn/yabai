import SwiftUI

/// Where the search came from: the pressed button on the screen. Nothing means it is simply there.
@MainActor @Observable public final class AppSearchPanelState {
    public private(set) var isPresented = true
    /// Cancel goes back into the button. Every other way out leaves the page to what was picked.
    public private(set) var returns = true
    public let origin: CGRect?
    public init(origin: CGRect? = nil) { self.origin = origin }
    public func dismiss(returning: Bool = true) {
        returns = returning
        isPresented = false
    }
}
public enum AppSearchPanelDefaults {
    public static let rowMargin: CGFloat = 8
    public static let rowPadding = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
    public static let resultTitle = LoopType.title.adjusted(size: 22, lineHeight: 26)
    static let resultArrow: CGFloat = 15
    public static let recentTitle = LoopType.title.adjusted(size: 17, lineHeight: 20)
    public static let recentLine = DesignTokens.Typography.labelMedium.adjusted(size: 13, lineHeight: 17)
    public static let columnGap: CGFloat = 36
    public static let pillJacket: CGFloat = 21
    static let glyph: CGFloat = 19
    static let glyphStart: CGFloat = 16

    /// Results stand in two columns where a row would otherwise be a long empty line.
    public static func columns(width: CGFloat, size: DynamicTypeSize) -> Int {
        width >= 760 && !size.isAccessibilitySize ? 2 : 1
    }
}

/// A search's whole header: the field, then Cancel. At rest it is the field alone.
public struct AppSearchBar: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Binding var query: String
    let placeholder: String
    let compactPlaceholder, contentDescription, fieldIdentifier: String?
    let cancel: String
    let searching: Bool
    let focus: Binding<Bool>
    let onSearch: (() -> Void)?
    let onCancel: () -> Void

    public init(query: Binding<String>, placeholder: String, compactPlaceholder: String? = nil,
                contentDescription: String? = nil, fieldIdentifier: String? = nil, cancel: String = "Cancel",
                searching: Bool = true, focus: Binding<Bool>, onSearch: (() -> Void)? = nil,
                onCancel: @escaping () -> Void) {
        _query = query; self.placeholder = placeholder; self.compactPlaceholder = compactPlaceholder
        self.contentDescription = contentDescription; self.fieldIdentifier = fieldIdentifier; self.cancel = cancel
        self.searching = searching; self.focus = focus; self.onSearch = onSearch; self.onCancel = onCancel
    }

    public var body: some View {
        HStack(spacing: .zero) {
            AppSearchField(query: $query, placeholder: placeholder, compactPlaceholder: compactPlaceholder,
                           contentDescription: contentDescription, focus: focus, onSearch: onSearch)
                .accessibilityIdentifier(fieldIdentifier ?? "search-field")
            if searching {
                Button(action: onCancel) {
                    Text(cancel).loopText(LoopControlType.headerLink).foregroundStyle(loop.action).fixedSize()
                        .padding(.leading, AppLayout.sheetLabelTop)
                        .frame(minHeight: AppLayout.iconTouchSize).contentShape(Rectangle())
                }.buttonStyle(AppPress()).accessibilityIdentifier("search-cancel")
                    .transition(reduced ? .opacity : .move(edge: .trailing).combined(with: .opacity))
            }
        }
    }
}

/// Names a group of results. The count stands beside the name, where the eye already is.
public struct AppSearchLabel: View {
    @Environment(\.loopColors) private var loop
    let text: String
    let count: String?
    let horizontalInset: CGFloat
    public init(_ text: String, count: String? = nil, horizontalInset: CGFloat = appGutter()) {
        self.text = text; self.count = count; self.horizontalInset = horizontalInset
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppLayout.headingGap) {
            Text(text).loopText(DesignTokens.Typography.sheetLabel).foregroundStyle(loop.onBackground)
            if let count { Text(count).loopText(LoopControlType.label).monospacedDigit().foregroundStyle(loop.muted) }
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        .padding(.horizontal, horizontalInset).padding(.top, AppLayout.sheetLabelTop).padding(.bottom, AppLayout.smallGap)
    }
}

/// Every result opens something.
public struct AppSearchArrow: View {
    @Environment(\.loopColors) private var loop
    public init() {}
    public var body: some View {
        LoopGlyph("right", size: AppSearchPanelDefaults.resultArrow).foregroundStyle(loop.muted)
            .flipsForRightToLeftLayoutDirection(true).accessibilityHidden(true)
    }
}

/// The last row of the results: the same words somewhere bigger.
public struct AppSearchEndRow: View {
    @Environment(\.loopColors) private var loop
    let label: String
    let action: () -> Void
    public init(_ label: String, action: @escaping () -> Void) { self.label = label; self.action = action }
    public var body: some View {
        AppCoverButton(label, action: action) {
            HStack(spacing: AppLayout.headingGap) {
                Text(label).loopText(LoopControlType.headerLink).multilineTextAlignment(.leading)
                LoopGlyph("next", size: AppLayout.smallIcon).flipsForRightToLeftLayoutDirection(true)
            }.foregroundStyle(loop.action).frame(minHeight: AppLayout.iconTouchSize)
        }
    }
}

/// Search on its own page. The pressed button grows into the field while the list's sheet comes up under it.
/// `leading` is where that sheet starts on a tablet, beside the books.
public struct AppSearchPanel<Results: View>: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Binding var query: String
    let placeholder: String
    let contentDescription, fieldIdentifier: String?
    let cancel: String
    let state: AppSearchPanelState
    let leading: CGFloat
    let autoFocus: Bool
    let scrollReset: Int
    let onSearch: (() -> Void)?
    let onCancel, onClosed: () -> Void
    let results: Results
    @State private var progress = 0.0
    @State private var focused = false

    public init(query: Binding<String>, placeholder: String, cancel: String = "Cancel", state: AppSearchPanelState,
                leading: CGFloat = 0, autoFocus: Bool = true, contentDescription: String? = nil,
                fieldIdentifier: String? = nil, scrollReset: Int = 0, onSearch: (() -> Void)? = nil,
                onCancel: @escaping () -> Void, onClosed: @escaping () -> Void, @ViewBuilder content: () -> Results) {
        _query = query; self.placeholder = placeholder; self.cancel = cancel; self.state = state
        self.leading = leading; self.autoFocus = autoFocus; self.contentDescription = contentDescription
        self.fieldIdentifier = fieldIdentifier; self.scrollReset = scrollReset; self.onSearch = onSearch
        self.onCancel = onCancel; self.onClosed = onClosed; results = content()
    }

    public var body: some View {
        GeometryReader { proxy in
            let page = proxy.frame(in: .global)
            let from = state.origin?.offsetBy(dx: -page.minX, dy: -page.minY)
            ZStack(alignment: .topLeading) {
                // The page underneath is only resting: no tap reaches it.
                Color.clear.contentShape(Rectangle()).ignoresSafeArea(edges: .bottom)
                SearchSheet(leading: from == nil ? 0 : leading, top: from.map { max(0, $0.minY - AppLayout.gridGap) } ?? 0,
                            progress: progress)
                    .fill(loop.background).ignoresSafeArea(edges: .bottom)
                    .modifier(SearchRamp(progress: progress, from: 0, to: 0.2))
                VStack(spacing: .zero) {
                    fieldRow
                    ScrollViewReader { scroll in
                        ScrollView {
                            VStack(alignment: .leading, spacing: .zero) {
                                Color.clear.frame(height: .zero).id("search-top")
                                results
                            }.padding(.bottom, AppLayout.contentBottom)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        #if os(iOS)
                        .scrollDismissesKeyboard(.immediately)
                        #endif
                        .onChange(of: scrollReset) { _, _ in scroll.scrollTo("search-top", anchor: .top) }
                    }
                }.modifier(SearchRamp(progress: progress, from: 0.45, to: 0.95))
                if let from, progress < 1 || !state.isPresented {
                    GrowingField(from: from, to: fieldFrame(width: page.width), progress: progress)
                }
            }
        }
        .onAppear {
            if autoFocus { focused = true }
            withAnimation(reduced || state.origin == nil ? nil : AppMotion.listFold) { progress = 1 }
        }
        .onChange(of: autoFocus) { _, value in focused = value }
        .onChange(of: state.isPresented) { _, visible in if !visible { close() } }
        .accessibilityAction(.escape, onCancel)
        #if os(macOS)
        .onExitCommand(perform: onCancel)
        #endif
    }

    /// Also used by static gallery snapshots because ImageRenderer cannot rasterize native scroll views.
    public var fieldRow: some View {
        AppSearchBar(query: $query, placeholder: placeholder, compactPlaceholder: "Search",
                     contentDescription: contentDescription, fieldIdentifier: fieldIdentifier, cancel: cancel,
                     focus: $focused, onSearch: onSearch, onCancel: onCancel)
            .padding(.horizontal, appGutter()).padding(.top, AppLayout.gridGap).padding(.bottom, AppLayout.headingGap)
    }

    private func fieldFrame(width: CGFloat) -> CGRect {
        CGRect(x: appGutter(), y: AppLayout.gridGap, width: max(0, width - 2 * appGutter()), height: AppSearchFieldDefaults.height)
    }

    private func close() {
        focused = false
        guard state.returns, state.origin != nil, !reduced else { return onClosed() }
        withAnimation(AppMotion.listFold, completionCriteria: .logicallyComplete) { progress = 0 } completion: { onClosed() }
    }
}

private func mix(_ start: CGFloat, _ end: CGFloat, _ progress: Double) -> CGFloat { start + (end - start) * CGFloat(progress) }

/// The list's sheet on its way to the whole page.
private struct SearchSheet: Shape {
    let leading, top: CGFloat
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let x = mix(leading, 0, progress), y = mix(top, 0, progress)
        let radius = DesignTokens.Radius.radiusSheet
        return UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius)
            .path(in: CGRect(x: rect.minX + x, y: rect.minY + y, width: rect.width - x, height: rect.height - y))
    }
}

/// Follow part of the movement. A plain opacity would share the whole of it.
private struct SearchRamp: ViewModifier, Animatable {
    var progress: Double
    let from, to: Double
    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    func body(content: Content) -> some View {
        content.opacity(min(1, max(0, (progress - from) / (to - from))))
    }
}

/// The button's glyph on its way to the field's start. The real field takes over at the end.
private struct GrowingField: View, Animatable {
    @Environment(\.loopColors) private var loop
    let from, to: CGRect
    var progress: Double
    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        let width = mix(from.width, to.width, progress), height = mix(from.height, to.height, progress)
        let glyph = AppSearchPanelDefaults.glyph
        Capsule().fill(loop.soft)
            .overlay(alignment: .leading) {
                LoopGlyph("search", size: glyph).foregroundStyle(loop.muted)
                    .padding(.leading, mix(min(AppSearchPanelDefaults.glyphStart, max(0, (from.width - glyph) / 2)),
                                           AppSearchPanelDefaults.glyphStart, progress))
            }
            .frame(width: max(0, width), height: max(0, height))
            .offset(x: mix(from.minX, to.minX, progress), y: mix(from.minY, to.minY, progress))
            .opacity(min(1, max(0, (1 - progress) / 0.3)))
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}
