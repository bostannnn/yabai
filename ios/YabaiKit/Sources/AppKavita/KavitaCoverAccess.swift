import AppCore
import CoreModel
import DataRepository
import FeatureLibraryCovers

let kavitaCoverStorage = RemoteCoverStorageDirectory(
  storageDirectoryName: KAVITA_COVER_DIRECTORY_NAME,
  legacyDirectoryName: KAVITA_LEGACY_COVER_DIRECTORY_NAME)

public final class KavitaCoverAccess: SourceCoverAccess {
  private let credentialStore: any KavitaCredentialStore
  public init(credentialStore: any KavitaCredentialStore) { self.credentialStore = credentialStore }

  public func remoteCoverUrl(item: ReadableItem) -> String? {
    rewriteRemoteAssetUrlForActiveServer(
      url: item.coverUrl, session: credentialStore.activeSessionFor(item: item))
  }

  public func backfillTarget(item: ReadableItem) -> DownloadedRemoteCoverBackfillTarget {
    DownloadedRemoteCoverBackfillTarget(
      storage: kavitaCoverStorage, baseFileName: item.remoteCacheFileName(extension: "cover"),
      legacyBaseFileNames: item.remoteLegacyCacheFileNames(
        extension: "cover", session: credentialStore.activeSessionFor(item: item)))
  }
}
