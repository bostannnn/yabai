import CoreModel
import Foundation

extension RemoteCoverCacheResolver {
  /// Only generated thumbnails below this store may be replaced. Never touch an
  /// imported image, the original, or a revision written since the failed decode.
  @concurrent package func repairThumbnail(_ file: URL, failed: CoverFileRevision) async throws -> Bool {
    let directory = file.deletingLastPathComponent()
    let name = directory.lastPathComponent
    guard directory.deletingLastPathComponent().standardizedFileURL.path
      == coverStore.filesDirectory.standardizedFileURL.path,
      let variant = LibraryCoverVariant.allCases.first(where: { name.hasSuffix("-thumbs-" + $0.fileKey) })
    else { return false }
    let storage = String(name.dropLast(("-thumbs-" + variant.fileKey).count))
    let suffix = "-" + variant.fileKey + ".jpg"
    guard storage.hasSuffix("-covers"), file.lastPathComponent.hasSuffix(suffix) else { return false }
    let base = String(file.lastPathComponent.dropLast(suffix.count)) + ".cover"
    return try await coverStore.withStorageLock(storageDirectoryName: storage) { [self] in
      try await coverStore.withStorageLock(storageDirectoryName: name) { [self] in
        try Task.checkCancellation()
        guard CoverFileRevision(file) == failed else { return true }
        guard let original = coverStore.cachedCoverFile(
          storageDirectoryName: storage, fileName: base, legacyDirectoryName: storage),
          canDecode(original.file)
        else { return false }
        let staging = directory.appendingPathComponent(UUID().uuidString + ".repair")
        defer { try? FileManager.default.removeItem(at: staging) }
        guard try await thumbnailGenerator.ensureThumbnail(
          sourceFile: original.file, destinationFile: staging, variant: variant) != nil
        else { return false }
        try Task.checkCancellation()
        guard CoverFileRevision(file) == failed else { return true }
        try staging.moveReplacing(target: file)
        coverStore.recordThumbnailFile(
          thumbnailDirectoryName: name, fileName: file.lastPathComponent, file: file)
        return true
      }
    }
  }
}
