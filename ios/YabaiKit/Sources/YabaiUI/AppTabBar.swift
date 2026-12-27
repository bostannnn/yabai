import SwiftUI
#if os(iOS)
import UIKit
#endif

extension AppTheme {
    // Paper's native selection sits on a darker glass pill than the other icons.
    var loopTabTint: Color {
        guard let palette = LoopColors.palettes[id] else { return tabBarTint.color }
        return id == .paper ? palette.action.mix(with: palette.onBackground, by: 0.6, in: .device) : palette.action
    }
    var tabBarTint: AppRGBA { colors[navigationSelectedContentToken] }
}

extension EnvironmentValues {
    // Only the active phone Library can ask the system glass bar to leave the screen.
    @Entry package var libraryScrollHidesDock: Binding<Bool>? = nil
}

public enum AppTab: String, CaseIterable, Sendable {
    case library, lists, journal, settings, search
    public static let initial = AppTab.library

    var dockIcon: AppIcons {
        switch self {
        case .library: .CollectionsBookmark
        case .lists: .ViewList
        case .journal: .History
        case .settings: .Settings
        case .search: .Search
        }
    }
}
/// Four independent navigation stacks and a scoped Search destination. The caller supplies the
/// source/series-specific search scope; `searchFrom` preserves the tab that invoked search.
public struct AppTabBar<Library: View, Lists: View, Journal: View, Settings: View, Search: View>: View {
    @Binding var selection: AppTab
    @Binding var query: String
    private var dockVisible: Bool
    /// The rail may outlive the bar: it takes no room from what replaces the bar at the bottom.
    private var railStays: Bool
    private var railSources: [AppRailSource]
    #if os(iOS)
    @State private var libraryTap = LibraryTabTap()
    @State private var hiddenByScroll = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.colorSchemeContrast) private var contrast
    private var allowsScrollHiding: Bool {
        phone && selection == .library && dockVisible && !reduceMotion && !voiceOver && !switchControl
          && !colors.highContrast && contrast != .increased
    }
    private var phone: Bool { UIDevice.current.userInterfaceIdiom == .phone }
    #else
    private var phone: Bool { false }
    #endif
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var searchFrom = AppTab.library
    @Environment(\.appTheme) private var theme
    let onLibraryReselected: (() -> Void)?
    private let libraryBackground: AnyView?
    private let path: ((AppTab) -> Binding<NavigationPath>)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.loopColors) private var colors
    let library: Library; let lists: Lists; let journal: Journal; let settings: Settings
    let search: (AppTab) -> Search; let searchPrompt: String; let usesNativeSearchField: Bool
    public init(selection: Binding<AppTab>, query: Binding<String>, searchPrompt: String = "Search library", usesNativeSearchField: Bool = true,
                dockVisible: Bool = true, railStays: Bool = false, railSources: [AppRailSource] = [], onLibraryReselected: (() -> Void)? = nil,
                libraryBackground: AnyView? = nil, path: ((AppTab) -> Binding<NavigationPath>)? = nil,
                @ViewBuilder library: () -> Library, @ViewBuilder lists: () -> Lists,
                @ViewBuilder journal: () -> Journal, @ViewBuilder settings: () -> Settings,
                @ViewBuilder search: @escaping (AppTab) -> Search) {
        self.dockVisible = dockVisible
        self.railStays = railStays
        self.railSources = railSources
        self.onLibraryReselected = onLibraryReselected
        self.libraryBackground = libraryBackground
        self.path = path
        _selection = selection; _query = query; self.searchPrompt = searchPrompt; self.usesNativeSearchField = usesNativeSearchField
        self.library = library(); self.lists = lists(); self.journal = journal(); self.settings = settings(); self.search = search
    }
    var tabSelection: Binding<AppTab> {
        Binding(get: { selection }, set: { next in
            #if os(iOS)
            libraryTap.selected()
            #endif
            let previous = selection
            if next == .search && previous != .search { searchFrom = previous }
            selection = next
            if next == .library && previous == .library { onLibraryReselected?() }
        })
    }
    private func destination<Content: View>(_ tab: AppTab, @ViewBuilder _ content: () -> Content) -> some View {
        Group {
            if let path { NavigationStack(path: path(tab)) { root(content()) } }
            else { NavigationStack { root(content()) } }
        }.tint(colors.action)
    }
    private func root<Content: View>(_ content: Content) -> some View {
        #if os(iOS)
        content
            .toolbar(phone && dockVisible && !(allowsScrollHiding && hiddenByScroll) ? .automatic : .hidden, for: .tabBar)
            .toolbarBackground(reduceTransparency || colors.highContrast ? .visible : .automatic, for: .tabBar)
        #else
        content
        #endif
    }
    private var tabs: some View {
        TabView(selection: tabSelection) {
            Tab(value: AppTab.library) {
                destination(.library) { library }
                    .background { libraryBackground }
                    #if os(iOS)
                    .environment(\.libraryScrollHidesDock, allowsScrollHiding ? $hiddenByScroll : nil)
                    .background {
                        if phone && dockVisible && onLibraryReselected != nil {
                            LibraryTabReselection(selection: tabSelection, interaction: libraryTap)
                        }
                    }
                    #endif
            } label: { Label { Text("Library") } icon: { AppTab.library.dockIcon.templateImage() } }
            .accessibilityIdentifier("loop-dock-library")
            Tab(value: AppTab.lists) { destination(.lists) { lists } } label: { Label { Text("Lists") } icon: { AppTab.lists.dockIcon.templateImage() } }
                .accessibilityIdentifier("loop-dock-lists")
            Tab(value: AppTab.journal) { destination(.journal) { journal } } label: { Label { Text("Journal") } icon: { AppTab.journal.dockIcon.templateImage() } }
                .accessibilityIdentifier("loop-dock-journal")
            Tab(value: AppTab.settings) { destination(.settings) { settings } } label: { Label { Text("Settings") } icon: { AppTab.settings.dockIcon.templateImage() } }
                .accessibilityIdentifier("loop-dock-settings")
            // On iPhone the search role puts the round button beside the glass bar.
            // The tablet rail still owns selection and uses a regular destination.
            Tab(value: AppTab.search, role: phone ? .search : nil) {
                destination(.search) {
                    if usesNativeSearchField { search(searchFrom).searchable(text: $query, prompt: searchPrompt) }
                    else { search(searchFrom) }
                }
            } label: { Label { Text("Search") } icon: { AppTab.search.dockIcon.templateImage() } }
            .accessibilityIdentifier("loop-dock-search")
        }.tint(theme.loopTabTint)
    }
    public var body: some View {
        #if os(iOS)
        if phone {
            tabs.tabBarMinimizeBehavior(selection == .library || reduceMotion ? .never : .onScrollDown)
                .onChange(of: allowsScrollHiding) { hiddenByScroll = false }
        } else {
            GeometryReader { proxy in
                let wide = proxy.size.width >= 840 && typeSize < .xxxLarge
                let railed = wide && (dockVisible || railStays)
                HStack(spacing: .zero) {
                    if railed { LoopRail(selection: tabSelection, sources: railSources) }
                    tabs.toolbar(.hidden, for: .tabBar)
                        .environment(\.loopRailVisible, railed)
                        .safeAreaInset(edge: .bottom, spacing: .zero) {
                            if dockVisible && !wide { LoopDock(selection: tabSelection) }
                        }
                }
            }
        }
        #else
        tabs
        #endif
    }
}
#Preview { KitPreview { TabBarPreview() } }
struct TabBarPreview: View {
    @State private var selection = AppTab.initial
    @State private var query = ""
    var body: some View {
        AppTabBar(selection: $selection, query: $query) {
            AppScreenHost { AppSectionHeading("All books", count: "1,474") }
        } lists: { AppScreenHost { AppSectionHeading("Your lists") } }
        journal: { AppScreenHost { Text("October 2026").appTextStyle(AppTypography.periodTitle) } }
        settings: { AppScreenHost { AppSheetLabel("Appearance") } }
        search: { _ in AppScreenHost { AppSectionHeading("Results") } }
    }
}
