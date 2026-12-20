import Darwin
import Foundation

/// A path survives atomic replacement. A decoded image belongs to one file revision.
package struct CoverFileRevision: Hashable, Sendable {
  private let inode: ino_t
  private let size: off_t
  private let seconds: Int
  private let nanos: Int

  package init?(_ file: URL) {
    var info = stat()
    guard file.isFileURL, lstat(file.path, &info) == 0,
      (info.st_mode & S_IFMT) == S_IFREG else { return nil }
    inode = info.st_ino
    size = info.st_size
    seconds = info.st_mtimespec.tv_sec
    nanos = info.st_mtimespec.tv_nsec
  }
}
