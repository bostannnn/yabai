import CoreModel
import FeatureDownloads
import Foundation

/// A source's temporary reader documents, separate from explicit downloads.
public protocol SourceDocumentReadCache: RemoteDocumentReadCache {
  func documentUriForReading(_ item: ReadableItem) async throws -> URL?
}
