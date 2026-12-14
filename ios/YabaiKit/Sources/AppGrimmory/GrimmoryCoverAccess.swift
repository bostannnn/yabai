import AppCore
import CoreModel
import DataRepository
import FeatureLibraryCovers

let grimmoryCoverStorage = RemoteCoverStorageDirectory(
  storageDirectoryName: GRIMMORY_COVER_DIRECTORY_NAME,
  legacyDirectoryName: GRIMMORY_LEGACY_COVER_DIRECTORY_NAME)

public final class GrimmoryCoverAccess: SourceCoverAccess {
  private let credentialStore: any GrimmoryCredentialStore
  public init(credentialStore: any GrimmoryCredentialStore) {
    self.credentialStore = credentialStore
  }

  public func remoteCoverUrl(item: ReadableItem) -> String? {
    rewriteRemoteAssetUrlForActiveServer(
      url: item.coverUrl, session: credentialStore.activeSessionFor(item: item))
  }

  public func backfillTarget(item: ReadableItem) -> DownloadedRemoteCoverBackfillTarget {
    DownloadedRemoteCoverBackfillTarget(
      storage: grimmoryCoverStorage, baseFileName: item.grimmoryCacheFileName(extension: "cover"),
      legacyBaseFileNames: item.grimmoryLegacyCacheFileNames(
        extension: "cover", session: credentialStore.activeSessionFor(item: item)))
  }
}
