import SwiftUI

extension AppTheme {
    // A native tab sits on the bar surface. Use the same ink as the active source.
    var loopTabTint: Color { LoopColors.palettes[id]?.action ?? tabBarTint.color }
    var tabBarTint: AppRGBA { colors[navigationSelectedContentToken] }
}

public enum AppTab: String, CaseIterable, Sendable {
    case library, lists, journal, settings, search
    public static let initial = AppTab.library
}
/// Four independent navigation stacks and a native search-role tab. The caller supplies the
/// source/series-specific search scope; `searchFrom` preserves the tab that invoked search.
public struct AppTabBar<Library: View, Lists: View, Journal: View, Settings: View, Search: View>: View {
    @Binding var selection: AppTab
    @Binding var query: String
    #if os(iOS)
    @State private var libraryTap = LibraryTabTap()
    #endif
    @State private var searchFrom = AppTab.library
    @Environment(\.appTheme) private var theme
    let onLibraryReselected: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.loopColors) private var colors
    let library: Library; let lists: Lists; let journal: Journal; let settings: Settings
    let search: (AppTab) -> Search; let searchPrompt: String; let usesNativeSearchField: Bool
    public init(selection: Binding<AppTab>, query: Binding<String>, searchPrompt: String = "Search library", usesNativeSearchField: Bool = true,
                onLibraryReselected: (() -> Void)? = nil,
                @ViewBuilder library: () -> Library, @ViewBuilder lists: () -> Lists,
                @ViewBuilder journal: () -> Journal, @ViewBuilder settings: () -> Settings,
                @ViewBuilder search: @escaping (AppTab) -> Search) {
        self.onLibraryReselected = onLibraryReselected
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
    private func destination<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        NavigationStack {
            #if os(iOS)
            content()
                .toolbarBackground(colors.raised, for: .tabBar)
                .toolbarBackground(reduceTransparency || colors.highContrast ? .visible : .automatic, for: .tabBar)
            #else
            content()
            #endif
        }
    }
    private var tabs: some View {
        TabView(selection: tabSelection) {
            Tab(value: AppTab.library) {
                destination { library }
                    #if os(iOS)
                    .background {
                        if onLibraryReselected != nil {
                            LibraryTabReselection(selection: tabSelection, interaction: libraryTap)
                        }
                    }
                    #endif
            } label: { Label { Text("Library") } icon: { AppIcons.CollectionsBookmark.templateImage() } }
            Tab(value: AppTab.lists) { destination { lists } } label: { Label { Text("Lists") } icon: { AppIcons.Checklist.templateImage() } }
            Tab(value: AppTab.journal) { destination { journal } } label: { Label { Text("Journal") } icon: { AppIcons.History.templateImage() } }
            Tab(value: AppTab.settings) { destination { settings } } label: { Label { Text("Settings") } icon: { AppIcons.Settings.templateImage() } }
            Tab(value: AppTab.search, role: .search) {
                destination {
                    if usesNativeSearchField { search(searchFrom).searchable(text: $query, prompt: searchPrompt) }
                    else { search(searchFrom) }
                }
            } label: { Label { Text("Search") } icon: { AppIcons.Search.templateImage() } }
        }.tint(theme.loopTabTint)
    }
    public var body: some View {
        #if os(iOS)
        tabs.tabBarMinimizeBehavior(reduceMotion ? .never : .onScrollDown)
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
