import CoreModel
import DataKavita
import DataRepository
import FeatureDownloads
import FeatureReaderComics
import Foundation

public typealias KavitaContentRepository = RemoteDocumentDownloadRepository<KavitaStoredSession>

extension RemoteDocumentDownloadRepository where Session == KavitaStoredSession {
  public convenience init(
    filesDirectory: URL, kavitaApiFactory: any KavitaApiFactory,
    kavitaCredentialStore: any KavitaCredentialStore,
    cacheInvalidationDispatcher: DownloadedRemoteComicCacheInvalidationDispatcher
  ) {
    let requests = KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore)
    let download: @Sendable (KavitaStoredSession, ReadableItem, String, URL) async throws -> Void =
      { session, item, remoteId, destination in
        try await writeFileAtomically(
          destination: destination, targetDescription: "downloaded Kavita file for \(item.title)"
        ) { temporaryFile in
          try await requests.run(session) { api, token, key in
            try await api.downloadChapter(
              accessToken: token, chapterId: remoteId, apiKey: key, destination: temporaryFile)
          }
        }
      }
    let store = requests.store
    self.init(
      sourceType: .KAVITA, filesDirectory: filesDirectory, storageDirectoryName: "kavita-documents",
      supportedFormats: Set(AppReadableFormats), sessionStore: store,
      missingSessionMessage: "Connect to Kavita before downloading remote comics.",
      download: download,
      onStoredDocumentChanged: { cacheInvalidationDispatcher.invalidate(itemId: $0.id) })
  }
}
