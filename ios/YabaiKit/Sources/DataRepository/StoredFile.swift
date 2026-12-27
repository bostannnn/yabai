import Darwin
import Foundation

/// Whether a regular file with something in it is there. FileManager's attributes also read the owner and the extended
/// attributes: over a whole library that took seconds, while the screens waited for their covers.
package func isNonemptyRegularFile(_ file: URL) -> Bool {
  file.withUnsafeFileSystemRepresentation { path in
    guard let path else { return false }
    var info = stat()
    return lstat(path, &info) == 0 && info.st_mode & S_IFMT == S_IFREG && info.st_size > 0
  }
}

/// The names in a folder, empty when there is no folder.
package func storedFileNames(_ directory: URL) -> [String] {
  (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
}
