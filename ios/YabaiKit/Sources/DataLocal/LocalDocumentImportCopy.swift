import CoreModel
import Darwin
import FeatureReaderComics
import Foundation
import UniformTypeIdentifiers

// The caller holds the import lock from filename selection through the DAO commit.
struct LocalImportCopy: Sendable {
  let record: LocalDocumentRecord
  let destination: URL
  let staged: URL?

  func discardStaging() {
    if let staged { unlink(staged.path) }
  }

  // Never overwrite a file added through Files while an archive was being probed. Keep
  // the inode for rollback so a user replacement does not get removed on a DB error.
  func install() throws -> (@Sendable () -> Void) {
    guard let staged else { return {} }
    let manager = FileManager.default
    try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
    let inode = try manager.attributesOfItem(atPath: staged.path)[.systemFileNumber] as? NSNumber
    try manager.moveItem(at: staged, to: destination)
    return {
      guard let inode, let current = try? FileManager.default.attributesOfItem(atPath: destination.path),
        current[.systemFileNumber] as? NSNumber == inode else { return }
      unlink(destination.path)
    }
  }
}

@concurrent func probeLocalDocumentCopy(url: URL, importsDirectory: URL, cacheDirectory: URL,
  probe: LocalDocumentImportProbe) async throws -> LocalImportCopy? {
  try Task.checkCancellation()
  guard url.isFileURL, isBareLocalDocumentName(url.lastPathComponent) else { return nil }
  let accessed = url.startAccessingSecurityScopedResource()
  defer { if accessed { url.stopAccessingSecurityScopedResource() } }
  let displayName = url.lastPathComponent
  let ownFile = url.standardizedFileURL.deletingLastPathComponent() == importsDirectory.standardizedFileURL
  if ownFile {
    guard try isRegularSource(url) else { return nil }
    let input = try FileHandle(forReadingFrom: url)
    try input.close()
    let contentType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType?.preferredMIMEType
    guard let record = try await probe.probe(url: url, displayName: displayName, contentType: contentType,
      relativeName: displayName, persistedUri: url.absoluteString) else { return nil }
    return LocalImportCopy(record: record, destination: url, staged: nil)
  }

  let staging = cacheDirectory.appendingPathComponent("local-import-staging")
  let temporary = staging.appendingPathComponent(UUID().uuidString)
  var keepStaging = false
  defer { if !keepStaging { unlink(temporary.path) } }
  try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
  let source = try copySource(url, to: temporary, securityScoped: accessed)
  try Task.checkCancellation()
  guard source.copied else { return nil }
  let (destination, exists) = try localDestination(for: temporary, named: displayName, in: importsDirectory)
  guard let record = try await probe.probe(url: temporary, displayName: displayName, contentType: source.contentType,
    relativeName: destination.lastPathComponent, persistedUri: destination.absoluteString) else { return nil }
  try Task.checkCancellation()
  keepStaging = !exists
  return LocalImportCopy(record: record, destination: destination, staged: exists ? nil : temporary)
}

private func isRegularSource(_ url: URL) throws -> Bool {
  do { return try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true }
  catch CocoaError.fileReadNoSuchFile { return false }
  catch CocoaError.fileNoSuchFile { return false }
}

private struct SourceCopy {
  let copied: Bool
  var contentType: String?
}

private func copySource(_ url: URL, to temporary: URL, securityScoped: Bool) throws -> SourceCopy {
  func copy(_ readable: URL) throws -> SourceCopy {
    try Task.checkCancellation()
    let values = try readable.resourceValues(forKeys: [.isRegularFileKey, .contentTypeKey])
    guard values.isRegularFile == true else { return SourceCopy(copied: false) }
    try FileManager.default.copyItem(at: readable, to: temporary)
    return SourceCopy(copied: true, contentType: values.contentType?.preferredMIMEType)
  }
  // A plain missing file remains an unsupported input. Provider placeholders must
  // first materialize under coordination, and their errors belong to the caller.
  // startAccessingSecurityScopedResource can also succeed for ordinary URLs
  // inside the process temporary directory, including a file already removed.
  let temporaryRoot = FileManager.default.temporaryDirectory.standardizedFileURL.path + "/"
  let localTemporaryFile = literalPrefix(url.standardizedFileURL.path, temporaryRoot)
  let ubiquitous = (try? url.resourceValues(forKeys: [.isUbiquitousItemKey]).isUbiquitousItem) == true
  if !ubiquitous && (!securityScoped || localTemporaryFile) {
    guard try isRegularSource(url) else { return SourceCopy(copied: false) }
    return try copy(url)
  }
  var coordinationError: NSError?
  var result: Result<SourceCopy, any Error>?
  NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
    result = Result { try copy(readable) }
  }
  try Task.checkCancellation()
  if let coordinationError { throw coordinationError }
  guard let result else { throw CocoaError(.fileReadUnknown) }
  return try result.get()
}

private func localDestination(for temporary: URL, named name: String, in directory: URL) throws -> (URL, Bool) {
  let base = directory.appendingPathComponent(name)
  let manager = FileManager.default
  func identicalFile(_ candidate: URL) throws -> URL? {
    guard candidate.isRegularLocalFile,
      manager.contentsEqual(atPath: candidate.path, andPath: temporary.path) else { return nil }
    // A case-insensitive volume can resolve two spellings to the same file.
    // Always key that file by the actual name stored in Documents.
    let path = try candidate.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
    let stored = path.map { URL(fileURLWithPath: $0).lastPathComponent } ?? candidate.lastPathComponent
    return directory.appendingPathComponent(stored)
  }
  if let match = try identicalFile(base) { return (match, true) }
  guard manager.fileExists(atPath: directory.path) else { return (base, false) }

  // Gaps remain after removals. Check *all* numbered siblings for a repeat before
  // selecting the first free slot. Only compare file contents for matching names.
  let prefix = base.deletingPathExtension().lastPathComponent + " ("
  let suffix = ")" + (base.pathExtension.isEmpty ? "" : "." + base.pathExtension)
  func numbered(_ i: Int) -> URL { directory.appendingPathComponent(prefix + String(i) + suffix) }
  let siblings = try manager.contentsOfDirectory(atPath: directory.path).compactMap { file -> Int? in
    guard literalPrefix(file, prefix), file.utf8.suffix(suffix.utf8.count).elementsEqual(suffix.utf8),
      let index = Int(String(decoding: file.utf8.dropFirst(prefix.utf8.count).dropLast(suffix.utf8.count), as: UTF8.self)),
      index >= 2, textEquals(numbered(index).lastPathComponent, file) else { return nil }
    return index
  }
  for index in siblings.sorted() {
    try Task.checkCancellation()
    if let match = try identicalFile(numbered(index)) { return (match, true) }
  }
  if !manager.fileExists(atPath: base.path) { return (base, false) }
  var index = 2
  while manager.fileExists(atPath: numbered(index).path) {
    try Task.checkCancellation()
    index += 1
  }
  return (numbered(index), false)
}

func removeLocalDocumentCopy(uri: String, importsDirectory: URL) {
  guard let url = URL(string: uri), url.isFileURL,
    url.standardizedFileURL.deletingLastPathComponent() == importsDirectory.standardizedFileURL else { return }
  // Never recursively remove a folder someone put in Files at the original path.
  if unlink(url.path) != 0 && errno != ENOENT {
    localImportLogger.warning("Could not remove a local document after deleting its library entry.")
  }
}
