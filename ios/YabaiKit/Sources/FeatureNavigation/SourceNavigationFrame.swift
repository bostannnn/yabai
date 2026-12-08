import CoreModel
import SwiftUI
import YabaiUI

extension SourceNavigationDestination {
  public var tab: AppTab? {
    switch self {
    case .source: .library
    case .lists: .lists
    case .journal: .journal
    case .settings: .settings
    case .addSource: nil
    }
  }
}
public struct SourceNavigationTabState: Equatable, Sendable {
  public private(set) var librarySource: SourceType
  public private(set) var selection: AppTab
  public init(destination: SourceNavigationDestination, initialSource: SourceType = .LOCAL) {
    librarySource = initialSource
    selection = destination.tab ?? .library
    receive(destination)
  }
  public mutating func receive(_ destination: SourceNavigationDestination) {
    if case .source(let source) = destination { librarySource = source }
    if let tab = destination.tab { selection = tab }
  }
  public mutating func select(_ tab: AppTab) -> SourceNavigationDestination? {
    selection = tab
    switch tab {
    case .library: return .source(sourceType: librarySource)
    case .lists: return .lists
    case .journal: return .journal
    case .settings: return .settings
    case .search: return nil
    }
  }
}
public struct SourceNavigationFrame<
  Library: View, Lists: View, Journal: View, Settings: View, Search: View
>: View {
  let selectedDestination: SourceNavigationDestination
  let onDestinationSelected: (SourceNavigationDestination) -> Void
  let library: (SourceType) -> Library
  let lists: Lists
  let journal: Journal
  let settings: Settings
  let search: (AppTab, SourceType) -> Search
  let searchPrompt: String
  @Binding var query: String
  @State private var tabs: SourceNavigationTabState
  public init(
    selectedDestination: SourceNavigationDestination, initialSource: SourceType = .LOCAL,
    onDestinationSelected: @escaping (SourceNavigationDestination) -> Void,
    query: Binding<String>, searchPrompt: String = "Search library",
    @ViewBuilder library: @escaping (SourceType) -> Library,
    @ViewBuilder lists: () -> Lists, @ViewBuilder journal: () -> Journal,
    @ViewBuilder settings: () -> Settings,
    @ViewBuilder search: @escaping (AppTab, SourceType) -> Search
  ) {
    self.selectedDestination = selectedDestination
    self.onDestinationSelected = onDestinationSelected
    _tabs = State(
      initialValue: .init(destination: selectedDestination, initialSource: initialSource))
    _query = query
    self.searchPrompt = searchPrompt
    self.library = library
    self.lists = lists()
    self.journal = journal()
    self.settings = settings()
    self.search = search
  }
  public var body: some View {
    AppTabBar(
      selection: Binding(
        get: { tabs.selection },
        set: { tab in
          if let destination = tabs.select(tab) { onDestinationSelected(destination) }
        }), query: $query, searchPrompt: searchPrompt
    ) {
      library(tabs.librarySource)
    } lists: {
      lists
    } journal: {
      journal
    } settings: {
      settings
    } search: { from in
      search(from, tabs.librarySource)
    }
    .onChange(of: selectedDestination) { _, destination in tabs.receive(destination) }
  }
}
