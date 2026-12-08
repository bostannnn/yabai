import CoreModel
import Testing
import YabaiUI

@testable import FeatureNavigation

struct SourceNavigationScreensTest {
  @Test("Added: destination to tab and back keeps the last library source") func destinations() {
    var state = SourceNavigationTabState(destination: .source(sourceType: .GRIMMORY))
    #expect(state.selection == .library)
    #expect(state.select(.lists) == .lists)
    #expect(state.select(.journal) == .journal)
    #expect(state.select(.settings) == .settings)
    #expect(state.select(.library) == .source(sourceType: .GRIMMORY))
    state.receive(.source(sourceType: .STUMP))
    state.receive(.journal)
    #expect(state.select(.search) == nil)
    #expect(state.select(.library) == .source(sourceType: .STUMP))
    state.receive(.addSource)
    #expect(state.selection == .library)
    #expect(SourceNavigationDestination.addSource.tab == nil)
    for destination: SourceNavigationDestination in [.lists, .journal, .settings] {
      state.receive(destination)
      #expect(state.selection == destination.tab)
    }
  }
  @Test("Added: source menu preserves order icons and current mark with optional Add a server")
  func menu() {
    let order: [SourceType] = [.GRIMMORY, .LOCAL, .STUMP, .KAVITA]
    let items = sourceNavigationMenuItems(
      sourceOrder: order, currentSource: .STUMP, showAddSource: false)
    #expect(items.map(\.destination) == order.map { .source(sourceType: $0) })
    #expect(items.map(\.icon) == [.Cloud, .Folder, .MenuBook, .CollectionsBookmark])
    #expect(items.map(\.selected) == [false, false, true, false])
    let added = sourceNavigationMenuItems(
      sourceOrder: order, currentSource: .STUMP, showAddSource: true)
    #expect(Array(added.dropLast()) == items)
    #expect(added.last?.label == "Add a server" && added.last?.destination == .addSource)
  }
  @Test("Added: consecutive reorder callbacks build on the local order") @MainActor func reorder() {
    var reports: [[SourceType]] = []
    let state = SourceOrderSettingsState(sourceOrder: [.KAVITA, .STUMP, .GRIMMORY, .LOCAL]) {
      reports.append($0)
    }
    state.move(from: 0, to: 1)
    state.move(from: 1, to: 2)
    #expect(
      reports == [[.STUMP, .KAVITA, .GRIMMORY, .LOCAL], [.STUMP, .GRIMMORY, .KAVITA, .LOCAL]])
    state.receive([.LOCAL, .KAVITA])
    state.move(from: 0, to: 1)
    #expect(reports.last == [.KAVITA, .LOCAL])
  }
}
