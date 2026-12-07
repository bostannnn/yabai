import Foundation
import Darwin
import Testing
import CoreNetwork

struct NetworkFailureClassificationTest {
  // Every named URL-code row in the production decision table, including rejected codes.
  @Test(arguments: [
    URLError.Code.timedOut, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost,
    .dnsLookupFailed, .notConnectedToInternet, .internationalRoamingOff, .callIsActive,
    .dataNotAllowed, .backgroundSessionWasDisconnected,
    .badServerResponse, .httpTooManyRedirects, .resourceUnavailable, .redirectToNonExistentLocation,
    .zeroByteResource, .cannotDecodeRawData, .cannotDecodeContentData, .cannotParseResponse,
    .requestBodyStreamExhausted, .downloadDecodingFailedMidStream, .downloadDecodingFailedToComplete,
    .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
    .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid,
    .clientCertificateRejected, .clientCertificateRequired,
    .fileDoesNotExist, .fileIsDirectory, .noPermissionsToReadFile, .dataLengthExceedsMaximum,
    URLError.Code(rawValue: NSURLErrorFileOutsideSafeArea), .cannotCreateFile, .cannotOpenFile, .cannotCloseFile,
    .cannotWriteToFile, .cannotRemoveFile, .cannotMoveFile,
  ])
  func retryableURLCodes(code: URLError.Code) {
    #expect(isRetryableNetworkFailure(URLError(code)))
    #expect(isRetryableNetworkFailure(NSError(domain: NSURLErrorDomain, code: code.rawValue)))
  }

  @Test(arguments: [
    URLError.Code.unknown, .cancelled, .badURL, .unsupportedURL, .userCancelledAuthentication,
    .userAuthenticationRequired, .appTransportSecurityRequiresSecureConnection,
    .cannotLoadFromNetwork, .backgroundSessionRequiresSharedContainer,
    .backgroundSessionInUseByAnotherProcess, URLError.Code(rawValue: -999_999),
  ])
  func nonRetryableURLCodes(code: URLError.Code) {
    #expect(!isRetryableNetworkFailure(URLError(code)))
  }

  @Test(arguments: [
    EPERM, ENOENT, EINTR, EIO, ENXIO, EBADF, EACCES, EBUSY, EEXIST, EXDEV, ENODEV,
    ENOTDIR, EISDIR, ENFILE, EMFILE, EFBIG, ENOSPC, ESPIPE, EROFS, EMLINK, EPIPE,
    EAGAIN, ENAMETOOLONG, ENOTEMPTY, ELOOP, EDQUOT, ESTALE, ENOBUFS, ENETDOWN,
    ENETUNREACH, ENETRESET, ECONNABORTED, ECONNRESET, ENOTCONN, ESHUTDOWN,
    ETIMEDOUT, ECONNREFUSED, EHOSTDOWN, EHOSTUNREACH,
    EADDRINUSE, EADDRNOTAVAIL, ENOTSOCK, EMSGSIZE, EPROTOTYPE, ENOPROTOOPT,
    EPROTONOSUPPORT, ESOCKTNOSUPPORT, EOPNOTSUPP, EPFNOSUPPORT, EAFNOSUPPORT,
    EISCONN, EALREADY, EINPROGRESS, ETOOMANYREFS, EDESTADDRREQ, EOVERFLOW, ENOLCK,
  ])
  func posixIOErrors(code: Int32) {
    #expect(isRetryableNetworkFailure(NSError(domain: NSPOSIXErrorDomain, code: Int(code))))
  }

  @Test(arguments: [Int(EINVAL), Int(ECANCELED), Int(EDOM), Int(ERANGE), Int(ENOSYS), 0, Int.max])
  func otherPOSIXErrors(code: Int) {
    #expect(!isRetryableNetworkFailure(NSError(domain: NSPOSIXErrorDomain, code: code)))
  }

  @Test(arguments: [0, 4, 255, 256, 257, 258, 259, 260, 261, 262, 263, 264, 512, 513, 514,
    516, 517, 518, 640, 642, 768, 769, 1023])
  func cocoaFileErrors(code: Int) {
    #expect(isRetryableNetworkFailure(NSError(domain: NSCocoaErrorDomain, code: code)))
  }

  @Test(arguments: [-1, 1024, 2048, 3072, 3328, 3840])
  func otherCocoaErrors(code: Int) {
    #expect(!isRetryableNetworkFailure(NSError(domain: NSCocoaErrorDomain, code: code)))
  }

  @Test func cancellationAndUnrelatedErrors() {
    enum ArgumentError: Error { case invalid }
    #expect(!isRetryableNetworkFailure(CancellationError()))
    #expect(!isRetryableNetworkFailure(ArgumentError.invalid))
    #expect(!isRetryableNetworkFailure(NSError(domain: "HTTP", code: 503)))
    #expect(!isRetryableNetworkFailure(DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "bad JSON"))))
  }

  @Test func walksUnderlyingErrors() {
    let inner = URLError(.secureConnectionFailed)
    let middle = NSError(domain: "Source", code: 1, userInfo: [NSUnderlyingErrorKey: inner])
    let outer = NSError(domain: "Repository", code: 2, userInfo: [NSUnderlyingErrorKey: middle])
    #expect(isRetryableNetworkFailure(outer))
    let cancelled = NSError(domain: "Source", code: 1, userInfo: [NSUnderlyingErrorKey: CancellationError()])
    #expect(!isRetryableNetworkFailure(cancelled))
    // Kotlin's `any` checks through even a cancellation/argument wrapper.
    let wrapper = NSError(domain: NSURLErrorDomain, code: URLError.cancelled.rawValue,
      userInfo: [NSUnderlyingErrorKey: inner])
    #expect(isRetryableNetworkFailure(wrapper))
    #expect(!isRetryableNetworkFailure(NSError(domain: "Source", code: 1,
      userInfo: [NSUnderlyingErrorKey: "not an error"])))
  }

  @Test func cyclicCauseChainTerminates() {
    final class CyclicError: NSError, @unchecked Sendable {
      override var userInfo: [String: Any] { [NSUnderlyingErrorKey: self] }
    }
    #expect(!isRetryableNetworkFailure(CyclicError(domain: "Cycle", code: 0)))
  }
}
