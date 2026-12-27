import CoreModel
import DataRepository
import Foundation
import Synchronization

/// Existing downloads can have a cover hash from an address or revision we no longer know.
/// Keep their actual name for both the directory snapshot and the per-file lock.
final class GrimmoryDocumentNames: Sendable {
  private let directory: URL
  private let aliases = Mutex<[String: String]?>(nil)

  init(directory: URL) { self.directory = directory }

  func name(_ item: ReadableItem, extension ext: String) -> String {
    let stable = item.remoteCacheFileName(extension: ext, coverUrl: nil, fileKey: item.remoteFileId)
    return aliases.withLock { names in
      if names == nil { names = legacyNames() }
      return names?[stable] ?? stable
    }
  }

  private func legacyNames() -> [String: String] {
    let files = Set(storedFileNames(directory))
    var result: [String: String] = [:]
    for file in files {
      guard let marker = file.range(of: "-cover-", options: [.literal, .backwards]),
        let dot = file.lastIndex(of: "."), dot > marker.upperBound
      else { continue }
      let hash = file[marker.upperBound..<dot]
      guard hash.utf8.count == 16, hash.allSatisfy(\.isHexDigit) else { continue }
      let stable = String(file[..<marker.lowerBound]) + file[dot...]
      guard !files.contains(stable), isNonemptyRegularFile(directory.appendingPathComponent(file)) else { continue }
      if let previous = result[stable] {
        let key: Set<URLResourceKey> = [.contentModificationDateKey]
        func date(_ name: String) -> Date {
          (try? directory.appendingPathComponent(name).resourceValues(forKeys: key).contentModificationDate) ?? .distantPast
        }
        if date(previous) >= date(file) { continue }
      }
      result[stable] = file
    }
    return result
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
