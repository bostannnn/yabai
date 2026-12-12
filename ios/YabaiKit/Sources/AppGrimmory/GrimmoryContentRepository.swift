import CoreModel
import DataGrimmory
import DataRepository
import FeatureDownloads
import Foundation

public protocol GrimmoryContentDataSource: RemoteItemDownloadDataSource {}
public typealias GrimmoryContentRepository = RemoteDocumentDownloadRepository<GrimmoryStoredSession>

extension RemoteDocumentDownloadRepository: GrimmoryContentDataSource
where Session == GrimmoryStoredSession {
  public convenience init(
    filesDirectory: URL, grimmoryApiFactory: any GrimmoryApiFactory,
    grimmoryCredentialStore: any GrimmoryCredentialStore,
    cacheInvalidationDispatcher: @escaping @Sendable (String) -> Void
  ) {
    let requests = GrimmorySessionRequests(grimmoryApiFactory, grimmoryCredentialStore)
    self.init(
      sourceType: .GRIMMORY, filesDirectory: filesDirectory,
      storageDirectoryName: "grimmory-documents",
      supportedFormats: Set(AppReadableFormats), sessionStore: requests.store,
      missingSessionMessage: "Connect to the active Grimmory server before opening remote books.",
      download: { session, item, remoteId, destination in
        try await requests.download(
          session, item: item, remoteId: remoteId, destination: destination,
          description: "downloaded Grimmory file for \(item.title)")
      },
      onStoredDocumentChanged: { cacheInvalidationDispatcher($0.id) },
      cacheFileName: { $0.grimmoryCacheFileName(extension: $1) })
  }
}

extension GrimmorySessionRequests {
  func download(
    _ session: GrimmoryStoredSession, item: ReadableItem, remoteId: String,
    destination: URL, description: String
  ) async throws {
    try await writeFileAtomically(destination: destination, targetDescription: description) {
      temporary in
      try await run(session) { api, token in
        try await api.downloadBookContent(
          accessToken: token, bookId: remoteId, destination: temporary,
          bookType: item.remoteFileType ?? item.format.rawValue)
      }
    }
  }
}
