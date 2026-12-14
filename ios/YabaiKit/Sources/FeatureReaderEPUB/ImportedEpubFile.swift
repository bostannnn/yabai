import CoreModel
import Foundation

/// IO stays on the concurrent executor, even when called by a main-actor screen.
@concurrent func prepareImportedEpubFile(cachesDirectory: URL, item: ReadableItem, documentUri: URL) async throws -> URL {
    try Task.checkCancellation()
    let directory = cachesDirectory.appendingPathComponent("epub-imports", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let outputURL = directory.appendingPathComponent(item.id + ".epub")
    let input = try FileHandle(forReadingFrom: documentUri)
    defer { try? input.close() }
    // FileOutputStream truncates an earlier import, but only after the input opened successfully.
    if !FileManager.default.fileExists(atPath: outputURL.path) {
        guard FileManager.default.createFile(atPath: outputURL.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
    }
    let output = try FileHandle(forWritingTo: outputURL)
    defer { try? output.close() }
    try output.truncate(atOffset: 0)
    while let data = try input.read(upToCount: 8192), !data.isEmpty {
        try Task.checkCancellation()
        try output.write(contentsOf: data)
    }
    try Task.checkCancellation()
    return outputURL
}
