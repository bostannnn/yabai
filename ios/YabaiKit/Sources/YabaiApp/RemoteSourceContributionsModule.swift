import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureLibrary
import FeatureLibraryCovers
import FeatureLists
import FeatureReaderComics
import FeatureReaderCore
import Foundation

struct SourceInputs: Sendable {
  let config: YabaiAppConfiguration
  let scope: TaskScope
  let http: URLSession
  let storage: any SessionSecureStorage
  let catalog: DatabaseRemoteCatalogRepository
  let sessions: RoomReaderSessionStore
  let journal: any JournalRepository
  let policy: RemoteSourceConnectivityPolicy
  let covers: RemoteCoverCacheResolver
  let invalidations: DownloadedRemoteComicCacheInvalidationDispatcher
  let previews: PersistentComicPagePreviewStore
  let work: ReaderWorkCoordinator
  let serverLists: ServerListDao

  func shelves(_ clients: any ServerShelfClient...) -> [any ServerShelfStore] {
    clients.map { RoomServerShelfStore(dao: serverLists, client: $0, now: config.clock) }
  }
}

func contributionsInSourceOrder<Value>(
  _ entries: some Collection<(key: SourceType, value: Value)>
) -> [Value] {
  SourceType.allCases.compactMap { source in
    entries.first { $0.key == source }?.value
  }
}

extension Dictionary where Key == SourceType {
  var inSourceOrder: [Value] { contributionsInSourceOrder(self) }
}

public struct RemoteSourceContributions: Sendable {
  public internal(set) var remoteSources: [SourceType: any RemoteSource] = [:]
  public internal(set) var documentReadCaches: [SourceType: any SourceDocumentReadCache] = [:]
  public internal(set) var covers: [SourceType: any RemoteCoverDataSource] = [:]
  public internal(set) var coverAccess: [SourceType: any SourceCoverAccess] = [:]
  public internal(set) var descriptions: [SourceType: any RemoteBookDescriptionSource] = [:]
  public internal(set) var comicPages: [SourceType: any SourceComicPages] = [:]
  public internal(set) var healthChecks: [SourceType: any RemoteSourceHealthCheck] = [:]
  public internal(set) var downloads: [SourceType: any RemoteItemDownloadDataSource & AnyObject] = [:]
  public internal(set) var progressSyncs: [SourceType: any SourceProgressSync] = [:]
  public internal(set) var journalPushers: [SourceType: any SourceRemoteJournalPusher] = [:]
  public internal(set) var addressPreferences: [SourceType: any RemoteServerAddressPreference] = [:]
  public internal(set) var serverLists: [SourceType: [any ServerShelfStore]] = [:]
  var seriesSizes: [SourceType: SeriesSizeRequest] = [:]
  var wantToRead: any ServerWantToRead = NoServerMirror()

  init(_ inputs: SourceInputs) {
    if inputs.config.servers.contains(.KAVITA) { addKavita(inputs) }
    if inputs.config.servers.contains(.GRIMMORY) { addGrimmory(inputs) }
  }

  // The coordinator accepts a literal KeyValuePairs to preserve iteration order.
  var orderedSources: KeyValuePairs<SourceType, any RemoteSource> {
    switch (remoteSources[.KAVITA], remoteSources[.GRIMMORY]) {
    case let (k?, g?): [.KAVITA: k, .GRIMMORY: g]
    case let (k?, nil): [.KAVITA: k]
    case let (nil, g?): [.GRIMMORY: g]
    case (nil, nil): [:]
    }
  }
}

// Want to read is a direct, required binding, unlike the multibound server shelves.
private struct NoServerMirror: ServerWantToRead {
  let sourceType = SourceType.LOCAL
  func seriesIdOf(_ item: ReadableItem) -> String? { nil }
  func add(seriesIds: ModelStringSet) async throws {}
  func remove(seriesIds: ModelStringSet) async throws {}
}
