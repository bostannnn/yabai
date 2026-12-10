import CoreModel
import FeatureReaderComics
import Foundation
import UniformTypeIdentifiers

// File coordination for the iOS copy mapping. Called under the repository's import lock so
// two simultaneous imports cannot choose the same free filename and overwrite each other.
@concurrent func probeLocalDocumentCopy(url: URL, importsDirectory: URL, cacheDirectory: URL,
  probe: LocalDocumentImportProbe) async throws -> LocalDocumentRecord? {
  try Task.checkCancellation()
  let accessed = url.startAccessingSecurityScopedResource()
  defer { if accessed { url.stopAccessingSecurityScopedResource() } }
  let displayName = url.lastPathComponent.isEmpty ? "Imported Document" : url.lastPathComponent
  let contentType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType?.preferredMIMEType
  let ownFile = url.isFileURL && url.standardizedFileURL.deletingLastPathComponent() == importsDirectory.standardizedFileURL
  if ownFile {
    do {
      guard url.isRegularLocalFile else { throw CocoaError(.fileReadUnknown) }
      let input = try FileHandle(forReadingFrom: url)
      try input.close()
    } catch {
      try Task.checkCancellation()
      localImportLogger.warning("Failed to read import for \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
      return nil
    }
    return try await probe.probe(url: url, displayName: displayName, contentType: contentType,
      relativeName: displayName, persistedUri: url.absoluteString)
  }
  let staging = cacheDirectory.appendingPathComponent("local-import-staging")
  let temporary = staging.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: temporary) }
  do {
    try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
    guard url.isFileURL, url.isRegularLocalFile else { throw CocoaError(.fileReadUnknown) }
    try FileManager.default.copyItem(at: url, to: temporary)
    try Task.checkCancellation()
  } catch {
    try Task.checkCancellation()
    if error is CancellationError { throw error }
    localImportLogger.warning("Failed to copy import for \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
    return nil
  }
  var destination = importsDirectory.appendingPathComponent(displayName)
  if FileManager.default.fileExists(atPath: destination.path),
    !FileManager.default.contentsEqual(atPath: destination.path, andPath: temporary.path) {
    let ext = destination.pathExtension
    let stem = destination.deletingPathExtension().lastPathComponent
    var index = 2
    repeat {
      let name = "\(stem) (\(index))" + (ext.isEmpty ? "" : "." + ext)
      destination = importsDirectory.appendingPathComponent(name)
      index += 1
    } while FileManager.default.fileExists(atPath: destination.path)
  }
  guard let record = try await probe.probe(url: temporary, displayName: displayName, contentType: contentType,
    relativeName: destination.lastPathComponent, persistedUri: destination.absoluteString) else { return nil }
  try Task.checkCancellation()
  do {
    try FileManager.default.createDirectory(at: importsDirectory, withIntermediateDirectories: true)
    try temporary.moveReplacing(target: destination)
  } catch {
    localImportLogger.warning("Failed to copy import for \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
    return nil
  }
  return record
}

@concurrent func removeLocalDocumentCopy(uri: String, importsDirectory: URL) async throws {
  try Task.checkCancellation()
  guard let url = URL(string: uri), url.isFileURL,
    url.standardizedFileURL.deletingLastPathComponent() == importsDirectory.standardizedFileURL else { return }
  // The row is already deleted. As with releasePersistableUriPermission, failure is best effort.
  _ = try await runSuspendCatching { try FileManager.default.removeItem(at: url) }
}
