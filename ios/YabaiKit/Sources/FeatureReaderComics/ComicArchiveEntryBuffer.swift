import Foundation

/// One sequential ZIP consumer or UnRAR callback owns this buffer. An entry
/// larger than the entire page-byte cache will be immediately evicted anyway.
/// Spill it to a private temporary file and return a read-only mapping so that
/// decoding a large scan doesn't require a second, growable heap allocation.
final class ComicArchiveEntryBuffer {
  private let threshold: Int
  private var data = Data()
  private var file: FileHandle?
  private(set) var fileURL: URL?
  private(set) var count = 0

  init(threshold: Int = ComicPageLoaderCacheSizing.pageByteCacheBytes()) {
    self.threshold = threshold
  }

  func append(_ chunk: Data) throws {
    try Task.checkCancellation()
    if file == nil, chunk.count > threshold - data.count {
      let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      try data.write(to: url, options: .withoutOverwriting)
      fileURL = url
      file = try FileHandle(forWritingTo: url)
      try file?.seekToEnd()
      data = Data()
    }
    if let file { try file.write(contentsOf: chunk) }
    else { data.append(chunk) }
    count += chunk.count
  }

  func finish() throws -> Data {
    try Task.checkCancellation()
    guard let fileURL, let file else { return data }
    try file.close()
    self.file = nil
    // Unlinking the backing file on release leaves the mapping valid.
    return try Data(contentsOf: fileURL, options: .alwaysMapped)
  }

  deinit {
    try? file?.close()
    if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
  }
}
