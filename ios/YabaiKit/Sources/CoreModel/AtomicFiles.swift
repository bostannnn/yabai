import Darwin
// Port of AtomicFiles.kt. Keep behavior aligned with Android.
import Foundation

public struct AtomicFileFinalizationError: Error, LocalizedError {
  public let targetDescription: String
  public let underlyingError: any Error
  public var errorDescription: String? { "Unable to finalize \(targetDescription)." }
}
/// Runs on the generic executor, within the caller's task (no detached work).
@concurrent public func writeFileAtomically(
  destination: URL, targetDescription: String,
  writeTemporaryFile: @Sendable (URL) async throws -> Void
) async throws {
  try Task.checkCancellation()
  let manager = FileManager.default
  try manager.createDirectory(
    at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
  let temporary = destination.deletingLastPathComponent().appendingPathComponent(
    destination.lastPathComponent + ".tmp")
  // Like File.delete, never recursively delete an unexpected directory at the staging path.
  if unlink(temporary.path) != 0 && errno != ENOENT {
    throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
  }
  defer { _ = unlink(temporary.path) }
  try await writeTemporaryFile(temporary)
  // Rename is the commit point. A cancellation reported after it would hide a published file.
  try Task.checkCancellation()
  do { try temporary.moveReplacing(target: destination) } catch {
    throw AtomicFileFinalizationError(targetDescription: targetDescription, underlyingError: error)
  }
}
extension URL {
  public func moveReplacing(target: URL) throws {
    // rename replaces atomically on the same filesystem, including an existing destination.
    if rename(path, target.path) == 0 { return }
    let code = errno
    if code == EXDEV {
      // Java's non-atomic fallback permits a cross-filesystem move.
      if FileManager.default.fileExists(atPath: target.path) {
        try FileManager.default.removeItem(at: target)
      }
      try FileManager.default.moveItem(at: self, to: target)
    } else {
      throw NSError(
        domain: NSPOSIXErrorDomain, code: Int(code), userInfo: [NSFilePathErrorKey: path])
    }
  }
}
