import Foundation
import Darwin

/// Equivalent of Kotlin's any-IOException-or-named-timeout cause-chain predicate.
/// This selects address failover, not a promise that retrying will fix the error.
/// Each node is classified, then NSUnderlyingErrorKey is followed (cycles terminate).
/// A nonretryable wrapper does not hide a retryable underlying error, as in Kotlin.
///
/// Decision table (URLError.Code names):
/// - YES, transport: timedOut, cannotFindHost, cannotConnectToHost, networkConnectionLost,
///   dnsLookupFailed, notConnectedToInternet, internationalRoamingOff, callIsActive,
///   dataNotAllowed, backgroundSessionWasDisconnected.
/// - YES, protocol/stream I/O: badServerResponse, httpTooManyRedirects, resourceUnavailable,
///   redirectToNonExistentLocation, zeroByteResource, cannotDecodeRawData,
///   cannotDecodeContentData, cannotParseResponse, requestBodyStreamExhausted,
///   downloadDecodingFailedMidStream, downloadDecodingFailedToComplete.
///   badServerResponse is a transport/protocol failure; HTTP 4xx/5xx statuses are not URLErrors.
/// - YES, TLS: secureConnectionFailed, serverCertificateHasBadDate,
///   serverCertificateUntrusted, serverCertificateHasUnknownRoot,
///   serverCertificateNotYetValid, clientCertificateRejected, clientCertificateRequired.
/// - YES, file I/O: fileDoesNotExist, fileIsDirectory, noPermissionsToReadFile,
///   dataLengthExceedsMaximum, fileOutsideSafeArea, cannotCreateFile, cannotOpenFile,
///   cannotCloseFile, cannotWriteToFile, cannotRemoveFile, cannotMoveFile.
/// - NO: unknown, cancelled, badURL, unsupportedURL, userCancelledAuthentication,
///   userAuthenticationRequired,
///   appTransportSecurityRequiresSecureConnection (local policy), cannotLoadFromNetwork
///   (cache-only policy), backgroundSessionRequiresSharedContainer,
///   backgroundSessionInUseByAnotherProcess; unrecognized codes are NO.
/// - POSIX YES: EPERM, ENOENT, EINTR, EIO, ENXIO, EBADF, EACCES, EBUSY, EEXIST,
///   EXDEV, ENODEV, ENOTDIR, EISDIR, ENFILE, EMFILE, EFBIG, ENOSPC, ESPIPE, EROFS,
///   EMLINK, EPIPE, EAGAIN, ENAMETOOLONG, ENOTEMPTY, ELOOP, EDQUOT, ESTALE,
///   ENOBUFS, ENETDOWN, ENETUNREACH, ENETRESET, ECONNABORTED, ECONNRESET,
///   ENOTCONN, ESHUTDOWN, ETIMEDOUT, ECONNREFUSED, EHOSTDOWN, EHOSTUNREACH,
///   EADDRINUSE, EADDRNOTAVAIL, ENOTSOCK, EMSGSIZE, EPROTOTYPE, ENOPROTOOPT,
///   EPROTONOSUPPORT, ESOCKTNOSUPPORT, EOPNOTSUPP, EPFNOSUPPORT, EAFNOSUPPORT,
///   EISCONN, EALREADY, EINPROGRESS, ETOOMANYREFS, EDESTADDRREQ, EOVERFLOW, ENOLCK.
///   All other POSIX codes (including EINVAL and ECANCELED) are NO.
/// - Cocoa: its documented file-error range 0...1023 is YES; other codes are NO.
/// - CancellationError and all other error domains/types are NO at that node.
/// Swift has no Java exception-name equivalents; timeout/address failures map above.
public func isRetryableNetworkFailure(_ error: any Error) -> Bool {
  var current: (any Error)? = error
  // Retain bridged errors so temporary NSError objects cannot reuse a visited address.
  var visited: [ObjectIdentifier: NSError] = [:]
  while let cause = current {
    let nsError = cause as NSError
    let identity = ObjectIdentifier(nsError)
    guard visited[identity] == nil else { return false }
    visited[identity] = nsError
    if !(cause is CancellationError), isRetryableNode(nsError) { return true }
    current = nsError.userInfo[NSUnderlyingErrorKey] as? any Error
  }
  return false
}

private func isRetryableNode(_ error: NSError) -> Bool {
  switch error.domain {
  case NSURLErrorDomain:
    switch URLError.Code(rawValue: error.code) {
    case .timedOut, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost,
      .dnsLookupFailed, .notConnectedToInternet, .internationalRoamingOff, .callIsActive,
      .dataNotAllowed, .backgroundSessionWasDisconnected,
      .badServerResponse, .httpTooManyRedirects, .resourceUnavailable, .redirectToNonExistentLocation,
      .zeroByteResource, .cannotDecodeRawData, .cannotDecodeContentData,
      .cannotParseResponse, .requestBodyStreamExhausted,
      .downloadDecodingFailedMidStream, .downloadDecodingFailedToComplete,
      .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
      .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid,
      .clientCertificateRejected, .clientCertificateRequired,
      .fileDoesNotExist, .fileIsDirectory, .noPermissionsToReadFile,
      .dataLengthExceedsMaximum, URLError.Code(rawValue: NSURLErrorFileOutsideSafeArea), .cannotCreateFile,
      .cannotOpenFile, .cannotCloseFile, .cannotWriteToFile, .cannotRemoveFile, .cannotMoveFile:
      return true
    case .unknown, .cancelled, .badURL, .unsupportedURL, .userCancelledAuthentication,
      .userAuthenticationRequired,
      .appTransportSecurityRequiresSecureConnection, .cannotLoadFromNetwork,
      .backgroundSessionRequiresSharedContainer, .backgroundSessionInUseByAnotherProcess:
      return false
    default: return false
    }
  case NSPOSIXErrorDomain:
    guard let code = Int32(exactly: error.code) else { return false }
    switch code {
    case EPERM, ENOENT, EINTR, EIO, ENXIO, EBADF, EACCES, EBUSY, EEXIST,
      EXDEV, ENODEV, ENOTDIR, EISDIR, ENFILE, EMFILE, EFBIG, ENOSPC, ESPIPE, EROFS,
      EMLINK, EPIPE, EAGAIN, ENAMETOOLONG, ENOTEMPTY, ELOOP, EDQUOT, ESTALE,
      ENOBUFS, ENETDOWN, ENETUNREACH, ENETRESET, ECONNABORTED, ECONNRESET,
      ENOTCONN, ESHUTDOWN, ETIMEDOUT, ECONNREFUSED, EHOSTDOWN, EHOSTUNREACH,
      EADDRINUSE, EADDRNOTAVAIL, ENOTSOCK, EMSGSIZE, EPROTOTYPE, ENOPROTOOPT,
      EPROTONOSUPPORT, ESOCKTNOSUPPORT, EOPNOTSUPP, EPFNOSUPPORT, EAFNOSUPPORT,
      EISCONN, EALREADY, EINPROGRESS, ETOOMANYREFS, EDESTADDRREQ, EOVERFLOW, ENOLCK:
      return true
    default: return false
    }
  case NSCocoaErrorDomain: return (0...1023).contains(error.code)
  default: return false
  }
}
