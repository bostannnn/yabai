import CoreModel
import CoreDatabase
import Testing
@testable import AppCore
@testable import YabaiApp

@MainActor struct SearchOpeningTests {
  @Test func threeOpeningsBuildOneIndex() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      owner.openLibrarySource(.GRIMMORY)
      let book = ReadableItem(id: "1", sourceType: .GRIMMORY, libraryId: "lib", title: "Apple", format: .PDF)
      try await frame.graph.stores.remoteCatalog.replaceSourceCatalog(
        sourceType: .GRIMMORY,
        libraries: [.init(id: "lib", sourceType: "GRIMMORY", title: "Test", remoteId: "1", contentType: "BOOKS")],
        items: [book.toEntity(updatedAtEpochMillis: 1)], syncGroups: [])
      try await eventually { owner.uiState.selectedSource == .GRIMMORY && owner.uiState.items.count == 1 }
      frame.select(.search)
      let worker = try #require(frame.sourceSearch?.computer)
      for _ in 0..<3 {
        if frame.search == nil { frame.select(.search) }
        let panel = try #require(frame.search)
        try await eventually { panel.revision > 0 }
        panel.setQuery("apple")
        try await eventually { panel.shown.map(\.id) == [book.id] }
        #expect(frame.sourceSearch?.computer === worker)
        frame.cancelSearch()
      }
      #expect(await worker.indexBuilds == 1)
    }
  }
}
