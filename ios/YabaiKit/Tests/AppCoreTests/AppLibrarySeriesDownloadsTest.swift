import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import Testing
@testable import AppCore

@MainActor struct AppLibrarySeriesDownloadsTest {
  private let issue = ReadableItem(id: "2", sourceType: .KAVITA, libraryId: "library",
    remoteId: "42", remoteFileType: "one", title: "Issue 2", format: .CBZ)

  @Test func waitsForFilesOfThisLibraryOnly() {
    var state = AppUiState(selectedSource: .KAVITA, hydratedSources: [.KAVITA], sourceItems: [issue])
    #expect(!state.seriesFilesKnown)
    state.remoteItemLocalStateKnownSourceLibraryScopeIds = ["another"]
    #expect(!state.seriesFilesKnown)
    state.remoteItemLocalStateKnownSourceLibraryScopeIds = [issue.remoteItemLocalStateSourceLibraryScopeId()]
    #expect(state.seriesFilesKnown)
    state.hydratedSources = []
    #expect(!state.seriesFilesKnown)
    state.hydratedSources = [.KAVITA, .LOCAL]
    state.isRemoteItemLocalStateKnown = true
    state.remoteItemLocalStateKnownSourceLibraryScopeIds = []
    #expect(state.seriesFilesKnown)
    state.selectedSource = .LOCAL
    #expect(!state.seriesFilesKnown)
  }

  @Test func distinctSeriesOrderKeepsRootScrollPosition() {
    var state = AppUiState(selectedSource: .KAVITA, libraryBrowseContextKey: "root")
    let root = state.libraryScrollContextKey
    state.librarySeriesUnreadFirst.toggle()
    #expect(state.libraryScrollContextKey == root)
    state.selectedSeriesKeys = [.KAVITA: "A"]
    state.libraryBrowseContextKey = "series A"
    let before = state.libraryScrollContextKey
    state.librarySeriesUnreadFirst.toggle()
    #expect(state.libraryScrollContextKey != before)
  }

  @Test func pileAloneRetainedUntilIssueLeavesCatalog() {
    let shelves = LibraryShelvesState(pile: [.init(item: issue, progress: nil, lastReadAtEpochMillis: 100)])
    var state = AppUiState(selectedSource: .KAVITA, items: [issue], libraryShelvesState: shelves)
    let retained = AppLibraryRetainedPresentations()
    retained.retain(state)
    #expect(retained.loadingRootShelvesFor(state) == shelves.asLoading())
    state.items = []
    #expect(retained.loadingRootShelvesFor(state) == nil)
    #expect(retained.presentationFor(state) == nil)
  }

  @Test func twoHundredExplicitIssuesNeedNoLookups() async throws {
    let items = (0..<200).map { index in issue.copy { $0.id = "issue\(index)" } }
    let pool = try await downloadSeriesMembers(items) { _ in
      Issue.record("Unexpected membership lookup")
      return []
    }
    #expect(pool.isEmpty)
  }

  @Test func eachSelectedContainerOnce() async throws {
    let firstID = try seriesContainerId(sourceType: .KAVITA, seriesKey: "one")
    let secondID = try seriesContainerId(sourceType: .KAVITA, seriesKey: "two")
    let first = issue.copy { $0.id = firstID }
    let second = issue.copy { $0.id = secondID }
    var calls: [String] = []
    let pool = try await downloadSeriesMembers([issue, first, second, first]) { item in
      calls.append(item.id)
      return [issue]
    }
    #expect(calls == [firstID, secondID])
    #expect(pool == [issue])
  }
}
