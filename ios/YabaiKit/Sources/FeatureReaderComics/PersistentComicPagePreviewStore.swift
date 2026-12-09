import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public final class PersistentComicPagePreviewStore: Sendable {
  private let rootDirectory: URL
  public init(rootDirectory: URL) { self.rootDirectory = rootDirectory }
  private func previewFile(_ key: String) -> URL {
    rootDirectory.appendingPathComponent(key.sha256Hex() + ".bin")
  }
  @concurrent public func readBytes(key: String) async throws -> Data? {
    try Task.checkCancellation()
    let file = previewFile(key)
    let manager = FileManager.default
    let attrs = try? manager.attributesOfItem(atPath: file.path)
    guard attrs?[.type] as? FileAttributeType == .typeRegular,
      (attrs?[.size] as? NSNumber)?.int64Value ?? 0 > 0
    else { return nil }
    try? manager.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
    let bytes = try Data(contentsOf: file)
    try Task.checkCancellation()
    return bytes
  }
  @concurrent public func writeBytes(key: String, bytes: Data) async throws {
    try Task.checkCancellation()
    if bytes.isEmpty { return }
    let manager = FileManager.default
    try? manager.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
    let destination = previewFile(key)
    let temporary = destination.appendingPathExtension("tmp")
    try? manager.removeItem(at: temporary)
    defer { try? manager.removeItem(at: temporary) }
    try bytes.write(to: temporary)
    var moved = false
    do {
      try temporary.moveReplacing(target: destination)
      moved = true
    } catch is CancellationError { throw CancellationError() } catch {
      try Task.checkCancellation()
    }
    if moved, let a = try? manager.attributesOfItem(atPath: destination.path),
      a[.type] as? FileAttributeType == .typeRegular, (a[.size] as? NSNumber)?.int64Value ?? 0 > 0
    {
      trimToMaxBytes()
    }
    try Task.checkCancellation()
  }
  @concurrent public func clear() async throws {
    try Task.checkCancellation()
    try? FileManager.default.removeItem(at: rootDirectory)
    try? FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
    try Task.checkCancellation()
  }
  private func trimToMaxBytes() {
    let m = FileManager.default
    let files =
      ((try? m.contentsOfDirectory(at: rootDirectory, includingPropertiesForKeys: nil)) ?? [])
      .compactMap { url -> (URL, Int64, Date)? in
        if url.lastPathComponent.hasSuffix(".tmp") { return nil }
        guard let a = try? m.attributesOfItem(atPath: url.path),
          a[.type] as? FileAttributeType == .typeRegular
        else { return nil }
        return (
          url, (a[.size] as? NSNumber)?.int64Value ?? 0,
          a[.modificationDate] as? Date ?? .distantPast
        )
      }.sorted { $0.2 < $1.2 }
    var total = files.reduce(Int64(0)) { $0 + $1.1 }
    for (url, length, _) in files {
      if total <= 256 * 1024 * 1024 { break }
      do {
        try m.removeItem(at: url)
        total -= length
      } catch {}
    }
  }
}
