import Foundation
import Testing

@testable import CoreModel

struct ReadableItemManualReadStatusActionTest {

  private func item(_ source: SourceType) -> ReadableItem {
    ReadableItem(
      id: source.remoteItemId("item-1"), sourceType: source,
      libraryId: source.remoteLibraryId("library-1"), remoteId: "item-1", title: "Item",
      format: .CBZ)
  }

  @Test("stump items hide manual read status actions while workaround is active")
  func case1() throws {
    #expect(!item(.STUMP).supportsManualReadStatusAction())
  }
  @Test("kavita items still expose manual read status actions")
  func case2() throws {
    #expect(item(.KAVITA).supportsManualReadStatusAction())
  }
  @Test("local items expose manual read status actions")
  func case3() throws {
    #expect(item(.LOCAL).supportsManualReadStatusAction())
  }
  @Test("grimmory items still expose manual read status actions")
  func case4() throws {
    #expect(item(.GRIMMORY).supportsManualReadStatusAction())
  }
}

extension ReadableItemManualReadStatusActionTest {
  @Test("kavita series containers still hide manual read status actions")
  func seriesContainer() throws {
    let id = try seriesContainerId(sourceType: .KAVITA, seriesKey: "series-1")
    let container = item(.KAVITA).copy { $0.id = id }
    #expect(!container.supportsManualReadStatusAction())
  }
}
