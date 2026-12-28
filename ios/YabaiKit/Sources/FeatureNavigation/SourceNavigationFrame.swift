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
    }
  }
}
public struct SourceNavigationFrame<
  Library: View, Lists: View, Journal: View, Settings: View
>: View {
  let selectedDestination: SourceNavigationDestination
  let onDestinationSelected: (SourceNavigationDestination) -> Void
  let library: (SourceType) -> Library
  let lists: Lists
  let journal: Journal
  let settings: Settings
  @State private var tabs: SourceNavigationTabState
  public init(
    selectedDestination: SourceNavigationDestination, initialSource: SourceType = .LOCAL,
    onDestinationSelected: @escaping (SourceNavigationDestination) -> Void,
    @ViewBuilder library: @escaping (SourceType) -> Library,
    @ViewBuilder lists: () -> Lists, @ViewBuilder journal: () -> Journal,
    @ViewBuilder settings: () -> Settings
  ) {
    self.selectedDestination = selectedDestination
    self.onDestinationSelected = onDestinationSelected
    _tabs = State(
      initialValue: .init(destination: selectedDestination, initialSource: initialSource))
    self.library = library
    self.lists = lists()
    self.journal = journal()
    self.settings = settings()
  }
  public var body: some View {
    AppTabBar(
      selection: Binding(
        get: { tabs.selection },
        set: { tab in
          if let destination = tabs.select(tab) { onDestinationSelected(destination) }
        })
    ) {
      library(tabs.librarySource)
    } lists: {
      lists
    } journal: {
      journal
    } settings: {
      settings
    }
    .onLatest(of: selectedDestination) { _, destination in tabs.receive(destination) }
  }
}
