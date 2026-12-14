import Foundation

/// Providers and atomic file moves can wrap the disk error. Only inspect the
/// type and code, since diagnostics may contain private file names or paths.
package func isStorageFull(_ error: any Error) -> Bool {
  var cause: any Error = error
  for _ in 0..<4 {
    if let failure = cause as? AtomicFileFinalizationError {
      cause = failure.underlyingError
      continue
    }
    let failure = cause as NSError
    if (failure.domain == NSCocoaErrorDomain && failure.code == CocoaError.fileWriteOutOfSpace.rawValue)
      || (failure.domain == NSPOSIXErrorDomain && failure.code == Int(ENOSPC)) {
      return true
    }
    guard let underlying = failure.userInfo[NSUnderlyingErrorKey] as? NSError else { return false }
    cause = underlying
  }
  return false
}
