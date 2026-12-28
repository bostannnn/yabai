import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureDownloads
import Foundation
import Synchronization

extension RemoteDocumentDownloadRepository: IndexedReaderStorage where Session == GrimmoryStoredSession {}

/// Existing downloads can have a cover hash from an address or revision we no longer know.
/// Keep every old name for cleanup, newest first for offline reads.
final class GrimmoryDocumentNames: Sendable {
  private let directory: URL
  private let aliases = Mutex<[String: [String]]?>(nil)

  init(directory: URL) { self.directory = directory }

  func name(_ item: ReadableItem, extension ext: String) -> (stable: String, legacy: [String]) {
    let stable = item.remoteCacheFileName(extension: ext, coverUrl: nil, fileKey: item.remoteFileId)
    return aliases.withLock { names in
      if names == nil { names = legacyNames() }
      return (stable, names?[stable] ?? [])
    }
  }

  private func legacyNames() -> [String: [String]] {
    var result: [String: [(name: String, date: Date)]] = [:]
    for file in storedFileNames(directory) {
      guard let marker = file.range(of: "-cover-", options: [.literal, .backwards]),
        let dot = file.lastIndex(of: "."), dot > marker.upperBound
      else { continue }
      let hash = file[marker.upperBound..<dot]
      guard hash.utf8.count == 16, hash.allSatisfy(\.isHexDigit) else { continue }
      let url = directory.appendingPathComponent(file, isDirectory: false)
      guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey]),
        values.isRegularFile == true
      else { continue }
      let stable = String(file[..<marker.lowerBound]) + file[dot...]
      result[stable, default: []].append((file, values.contentModificationDate ?? .distantPast))
    }
    return result.mapValues { $0.sorted { $0.date > $1.date }.map(\.name) }
  }
}

extension ReadableItem {
  public func grimmoryCacheFileName(extension ext: String) -> String {
    grimmoryCacheFileName(extension: ext, coverUrl: coverUrl)
  }
  public func grimmoryCacheFileName(extension ext: String, coverUrl: String?) -> String {
    remoteCacheFileName(extension: ext, coverUrl: coverUrl, fileKey: remoteFileId)
  }
  public func grimmoryLegacyCacheFileNames(
    extension ext: String, session: (any StoredSourceSession)? = nil
  ) -> [String] {
    remoteLegacyCacheFileNames(extension: ext, session: session, fileKey: remoteFileId)
  }
}
