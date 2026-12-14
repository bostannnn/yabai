import AppCore
import AppGrimmory
import AppKavita
import CoreModel
import Testing
@testable import YabaiApp

@Suite("Finding 3 · RemoteSourcesContractTest") @MainActor
struct RemoteSourcesContractTest {
  @Test("Hilt binds exactly one matching implementation for every remote source")
  func hiltBindsExactlyOneMatchingImplementationForEveryRemoteSource() async throws {
    try await withAssemblyGraph { stores in
      let maps = stores.contributions
      let sources = maps.remoteSources
      let expected = Set(SourceType.allCases.filter { $0 != .LOCAL })
      #expect(Set(sources.keys) == expected)
      let keys = maps.orderedSources.map(\.key)
      #expect(Set(keys) == expected)
      #expect(keys.count == Set(keys).count)
      #expect(sources[.KAVITA] is AppKavitaRemoteSource)
      #expect(sources[.GRIMMORY] is AppGrimmoryRemoteSource)
      for (key, source) in sources { #expect(source.sourceType == key) }
    }
  }

  @Test("Kavita capabilities match its implemented adapters")
  func kavitaCapabilitiesMatchItsImplementedAdapters() async throws {
    try await withAssemblyGraph { stores in
      let source = try #require(stores.contributions.remoteSources[.KAVITA])
      #expect(Set(source.capabilities) == [
        .LIBRARY_LIST, .FAST_SYNC, .COMIC_PAGE_STREAMING, .SERVER_COLLECTIONS, .READING_LISTS,
        .WANT_TO_READ, .JOURNAL_SESSION_PUSH, .BOOK_DESCRIPTIONS, .PROGRESS_SYNC,
      ])
    }
  }

  @Test("Grimmory capabilities include selective history refresh and magic shelves")
  func grimmoryCapabilitiesIncludeSelectiveHistoryRefreshAndMagicShelves() async throws {
    try await withAssemblyGraph { stores in
      let source = try #require(stores.contributions.remoteSources[.GRIMMORY])
      #expect(Set(source.capabilities) == [
        .FAST_SYNC, .SERVER_SHELVES, .SMART_SHELVES, .JOURNAL_SESSION_PUSH, .BOOK_DESCRIPTIONS,
        .PROGRESS_SYNC,
      ])
    }
  }
}
