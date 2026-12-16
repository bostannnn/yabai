import Foundation
import Darwin

/// Streams a body (including URLSession.AsyncBytes) to a newly created or truncated file.
/// Keeps at most 8 KiB buffered. The caller owns the task; cancellation and stream/file
/// errors propagate, leaving any already-written bytes in place, as on Android.
/// Cancellation is checked before reading and once per 8 KiB chunk, including the tail.
public func writeBody<Bytes: AsyncSequence>(
  _ bytes: Bytes, to destination: URL
) async throws where Bytes.Element == UInt8 {
  try await withOutputFile(destination) { output in
    var buffer = [UInt8](repeating: 0, count: 8 * 1024)
    var iterator = bytes.makeAsyncIterator()
    try Task.checkCancellation()
    while true {
      var count = 0
      while count < buffer.count, let byte = try await iterator.next() {
        buffer[count] = byte
        count += 1
      }
      try Task.checkCancellation()
      if count > 0 {
        try output.write(contentsOf: buffer.prefix(count))
      }
      if count < buffer.count { break }
    }
  }
}

package enum BodyProgress {
  @TaskLocal package static var report: (@Sendable (Int64, Int64?) async -> Void)?
}

/// Same bounded writer with a concrete iterator so URLSession's buffered next() can
/// inline in release builds instead of paying generic async dispatch for every byte.
/// Cancellation is checked before reading and once per 8 KiB chunk, including the tail.
public func writeBody(_ bytes: URLSession.AsyncBytes, to destination: URL, expected: Int64? = nil) async throws {
  try await withOutputFile(destination) { output in
    var buffer = [UInt8](repeating: 0, count: 8 * 1024)
    var iterator = bytes.makeAsyncIterator()
    let progress = BodyProgress.report
    var received: Int64 = 0
    var nextReport = ContinuousClock.now
    try Task.checkCancellation()
    while true {
      var count = 0
      while count < buffer.count, let byte = try await iterator.next() {
        buffer[count] = byte
        count += 1
      }
      try Task.checkCancellation()
      if count > 0 {
        try output.write(contentsOf: buffer.prefix(count))
        received += Int64(count)
        if let progress, ContinuousClock.now >= nextReport || received == expected {
          await progress(received, expected)
          nextReport = .now + .milliseconds(200)
        }
      }
      if count < buffer.count { break }
    }
  }
}

/// Full-document requests never send Range. A partial response, login page or short
/// transfer must fail while the bytes are still in the repository's staging file.
package func writeDocumentBody(
  _ bytes: URLSession.AsyncBytes, response: HTTPURLResponse, to destination: URL
) async throws {
  try Task.checkCancellation()
  guard response.statusCode == 200,
    response.value(forHTTPHeaderField: "Content-Range") == nil,
    response.mimeType?.lowercased() != "text/html",
    response.mimeType?.lowercased() != "application/xhtml+xml"
  else { throw URLError(.badServerResponse) }

  let encoding = response.value(forHTTPHeaderField: "Content-Encoding")?.lowercased()
  let identity = (encoding == nil || encoding == "identity")
    && response.value(forHTTPHeaderField: "Transfer-Encoding") == nil
  let expected = identity && response.expectedContentLength > 0 ? response.expectedContentLength : nil
  try await writeBody(bytes, to: destination, expected: expected)
  try Task.checkCancellation()
  let attributes = try FileManager.default.attributesOfItem(atPath: destination.path)
  guard let size = attributes[.size] as? NSNumber, size.int64Value > 0 else {
    throw URLError(.zeroByteResource)
  }
  // URLSession delivers decoded bytes. Encoded lengths describe the wire representation.
  if identity,
    let declared = response.value(forHTTPHeaderField: "Content-Length"),
    Int64(declared.trimmingCharacters(in: .whitespaces)) != size.int64Value
  {
    throw URLError(.networkConnectionLost)
  }
}

private func withOutputFile(
  _ destination: URL, write: (FileHandle) async throws -> Void
) async throws {
  guard destination.isFileURL else { throw CocoaError(.fileWriteUnsupportedScheme) }
  // open(O_TRUNC) mirrors File.outputStream() without a create/check/open race, and
  // unlike FileManager.createFile it reports the actual filesystem failure.
  let descriptor = try destination.withUnsafeFileSystemRepresentation { path -> Int32 in
    guard let path else { throw CocoaError(.fileWriteInvalidFileName) }
    return Darwin.open(path, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o666)
  }
  guard descriptor >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
  let output = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
  do {
    try await write(output)
  } catch {
    // Preserve the primary stream/write/cancellation failure if closing also fails.
    try? output.close()
    throw error
  }
  try output.close()
}
