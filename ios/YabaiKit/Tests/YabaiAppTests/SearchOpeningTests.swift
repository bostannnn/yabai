import CoreModel
import CoreDatabase
import FeatureLibrary
import Observation
import Synchronization
import Testing
@testable import AppCore
@testable import YabaiApp

@MainActor struct SearchOpeningTests {
  /// SwiftUI can draw the page from inside the notice. A search that is gone must be gone there already.
  @Test func theNoticeComesAfterTheSearchIsGone() async throws {
    try await withFrame { frame, _ in
      frame.graph.owner.openLibrarySource(.GRIMMORY)
      try await eventually { frame.graph.owner.uiState.selectedSource == .GRIMMORY }
      frame.openSearch()
      #expect(frame.search != nil)
      let gone = Mutex(false)
      withObservationTracking {
        _ = frame.search
      } onChange: {
        MainActor.assumeIsolated {
          let none = frame.search == nil
          gone.withLock { $0 = none }
        }
      }
      frame.cancelSearch()
      #expect(gone.withLock { $0 })
    }
  }

  @Test func memoryWarningReleasesOnlyAnIdleIndex() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      owner.openLibrarySource(.GRIMMORY)
      let book = ReadableItem(id: "1", sourceType: .GRIMMORY, libraryId: "lib", title: "Apple", format: .PDF)
      try await frame.graph.stores.remoteCatalog.replaceSourceCatalog(
        sourceType: .GRIMMORY,
        libraries: [.init(id: "lib", sourceType: "GRIMMORY", title: "Test", remoteId: "1", contentType: "BOOKS")],
        items: [book.toEntity(updatedAtEpochMillis: 1)], syncGroups: [])
      try await eventually { owner.uiState.selectedSource == .GRIMMORY && owner.uiState.items.count == 1 }
      weak var worker: LibraryPanelSearch?
      for _ in 0..<2 {
        frame.openSearch()
        let panel = try #require(frame.search)
        worker = frame.sourceSearch?.computer
        frame.releaseIdleSearch()
        panel.setQuery("apple")
        try await eventually { panel.shown.map(\.id) == [book.id] }
        #expect(await worker?.indexBuilds == 1)
        frame.cancelSearch()
        #expect(worker != nil)
        frame.releaseIdleSearch()
        try await eventually { worker == nil }
      }
    }
  }

  @Test func idleIndexIsReleasedOnSignOutAndSourceChange() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      owner.openLibrarySource(.GRIMMORY)
      try await eventually { owner.uiState.selectedSource == .GRIMMORY }
      let connected = owner.uiState.withConnection(
        .GRIMMORY, .init(source: .GRIMMORY, hasStoredSession: true, isSessionKnown: true))
      frame.openSearch()
      frame.updateSearch(connected)
      frame.cancelSearch()
      frame.updateSearch(connected)
      #expect(frame.sourceSearch != nil)
      frame.updateSearch(connected.withConnection(.GRIMMORY, .init(source: .GRIMMORY, isSessionKnown: true)))
      #expect(frame.sourceSearch == nil)

      frame.openSearch()
      frame.cancelSearch()
      #expect(frame.sourceSearch != nil)
      frame.updateSearch(AppUiState(selectedSource: .LOCAL))
      #expect(frame.sourceSearch == nil)

      frame.openSearch()
      frame.updateSearch(connected)
      frame.updateSearch(connected.withConnection(.GRIMMORY, .init(source: .GRIMMORY, isSessionKnown: true)))
      #expect(frame.search != nil && frame.sourceSearch != nil)
      frame.cancelSearch()
      #expect(frame.sourceSearch == nil)
    }
  }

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
      frame.openSearch()
      let worker = try #require(frame.sourceSearch?.computer)
      for _ in 0..<3 {
        if frame.search == nil { frame.openSearch() }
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
