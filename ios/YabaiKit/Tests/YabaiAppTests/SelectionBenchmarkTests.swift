import AppCore
import CoreModel
import Foundation
import Testing
@testable import YabaiApp

@MainActor @Suite(.enabled(if: ProcessInfo.processInfo.environment["YABAI_BENCHMARKS"] == "1"))
struct SelectionBenchmarkTests {
  @Test func pageTurnSelection() throws {
    let catalog = try LaunchCatalog()
    let book = try #require(catalog.items.last)
    var ui = AppUiState(selectedItemId: book.id, activeReader: .EPUB,
                        items: catalog.items, selectedReaderItem: book)
    #expect(ui.items.count == 20_000)
    #expect(ui.selectedItem == book)
    var selection: [LaunchSample] = []
    var reading: [LaunchSample] = []
    for page in 1...3 {
      ui.progressByItemId[book.id] = .init(
        label: "\(page)%", fraction: Float(page) / 100, lastReadAtEpochMillis: Int64(page))
      let lookup = LaunchTimer()
      let item = ui.selectedItem
      selection.append(lookup.stop())
      let check = LaunchTimer()
      let active = ui.isReading
      reading.append(check.stop())
      #expect(item == book)
      #expect(active)
    }
    LaunchSample.check("Page turn selectedItem", selection, cpuLimit: .milliseconds(5))
    LaunchSample.check("Page turn isReading", reading, cpuLimit: .milliseconds(5))
  }
}
