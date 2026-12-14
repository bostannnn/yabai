import AppCore
import AppGrimmory
import AppKavita
import CoreDatabase
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureLists
import Testing
@testable import YabaiApp

@Suite("Finding 3 · RemoteSourceContributionsContractTest") @MainActor
struct RemoteSourceContributionsContractTest {
  private let servers: Set<SourceType> = [.KAVITA, .GRIMMORY]

  @Test("every server contributes its cover and connectivity implementations")
  func everyServerContributesItsCoverAndConnectivityImplementations() async throws {
    try await withAssemblyGraph { stores in
      let maps = stores.contributions
      #expect(Set(maps.covers.keys) == servers)
      #expect(maps.covers[.KAVITA] is KavitaCoverRepository)
      #expect(maps.covers[.GRIMMORY] is GrimmoryCoverRepository)
      #expect(Set(maps.coverAccess.keys) == servers)
      #expect(maps.coverAccess[.KAVITA] is KavitaCoverAccess)
      #expect(maps.coverAccess[.GRIMMORY] is GrimmoryCoverAccess)
      #expect(Set(maps.healthChecks.keys) == servers)
      #expect(maps.healthChecks[.KAVITA] is KavitaRemoteSourceHealthCheck)
      #expect(maps.healthChecks[.GRIMMORY] is GrimmoryRemoteSourceHealthCheck)
      #expect(Set(maps.addressPreferences.keys) == servers)
      let k = try #require(maps.addressPreferences[.KAVITA] as? SourceSessionServerAddressPreference<KavitaStoredSession>)
      let g = try #require(maps.addressPreferences[.GRIMMORY] as? SourceSessionServerAddressPreference<GrimmoryStoredSession>)
      #expect(Mirror(reflecting: k).descendant("store") is KeychainKavitaCredentialStore)
      #expect(Mirror(reflecting: g).descendant("store") is KeychainGrimmoryCredentialStore)
    }
  }

  @Test("every server contributes downloads and progress but only journal servers contribute pushers")
  func everyServerContributesDownloadsAndProgressButOnlyJournalServersContributePushers() async throws {
    try await withAssemblyGraph { stores in
      let maps = stores.contributions
      #expect(Set(maps.downloads.keys) == servers)
      #expect(maps.downloads[.KAVITA] is KavitaContentRepository)
      #expect(maps.downloads[.GRIMMORY] is GrimmoryContentRepository)
      #expect(Set(maps.progressSyncs.keys) == servers)
      #expect(maps.progressSyncs[.KAVITA] is KavitaProgressSyncService)
      #expect(maps.progressSyncs[.GRIMMORY] is GrimmoryProgressSyncService)
      #expect(Set(maps.journalPushers.keys) == servers)
      #expect(maps.journalPushers[.KAVITA] is KavitaSourceJournalPusher)
      #expect(maps.journalPushers[.GRIMMORY] is GrimmorySourceJournalPusher)
    }
  }

  @Test("reader contributions preserve each server's implemented subset")
  func readerContributionsPreserveEachServersImplementedSubset() async throws {
    try await withAssemblyGraph { stores in
      let maps = stores.contributions
      #expect(Set(maps.comicPages.keys) == [.KAVITA])
      #expect(maps.comicPages[.KAVITA] is KavitaPageSource)
      #expect(Set(maps.descriptions.keys) == servers)
      #expect(maps.descriptions[.KAVITA] is KavitaBookDescriptionSource)
      #expect(maps.descriptions[.GRIMMORY] is GrimmoryBookDescriptionSource)
      #expect(Set(maps.documentReadCaches.keys) == [.GRIMMORY])
      #expect(maps.documentReadCaches[.GRIMMORY] is GrimmoryDocumentReadCache)
    }
  }

  @Test("list contributions retain their server and client order")
  func listContributionsRetainTheirServerAndClientOrder() async throws {
    try await withAssemblyGraph { stores in
      let lists = stores.contributions.serverLists
      #expect(Set(lists.keys) == servers)
      let expected: [SourceType: [Any.Type]] = [
        .KAVITA: [KavitaReadingListClientAdapter.self, KavitaCollectionClientAdapter.self],
        .GRIMMORY: [GrimmoryMagicShelfClientAdapter.self, GrimmoryShelfClientAdapter.self],
      ]
      var database: AnyObject?
      for (source, types) in expected {
        let shelves = try #require(lists[source])
        #expect(shelves.count == types.count)
        for (shelf, expectedType) in zip(shelves, types) {
          #expect(shelf.sourceType == source)
          let store = try #require(shelf as? RoomServerShelfStore<ServerListDao>)
          // Inspect the actual private inputs without exposing them in the kit's API.
          let fields = Mirror(reflecting: store)
          let client = try #require(fields.descendant("client") as? any ServerShelfClient)
          let dao = try #require(fields.descendant("dao") as? ServerListDao)
          #expect(type(of: client) == expectedType)
          if let database { #expect(dao.database as AnyObject === database) }
          else { database = dao.database as AnyObject }
        }
      }
      #expect(stores.serverLists.all.map(\.kind) == [
        .ServerReadingList, .ServerCollection, .ServerMagicShelf, .ServerShelf,
      ])
    }
  }

  @Test("all contribution maps have empty multibinding declarations")
  func allContributionMapsHaveEmptyMultibindingDeclarations() async throws {
    try await withAssemblyGraph(servers: []) { stores in
      let maps = stores.contributions
      #expect(maps.documentReadCaches.isEmpty)
      #expect(maps.remoteSources.isEmpty)
      #expect(maps.covers.isEmpty)
      #expect(maps.coverAccess.isEmpty)
      #expect(maps.descriptions.isEmpty)
      #expect(maps.comicPages.isEmpty)
      #expect(maps.healthChecks.isEmpty)
      #expect(maps.downloads.isEmpty)
      #expect(maps.progressSyncs.isEmpty)
      #expect(maps.journalPushers.isEmpty)
      #expect(maps.addressPreferences.isEmpty)
      #expect(maps.serverLists.isEmpty)
    }
  }
}
