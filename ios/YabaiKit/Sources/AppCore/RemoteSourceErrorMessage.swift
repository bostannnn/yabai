import CoreModel
import Foundation

extension Error {
  // Address failover also retries file and TLS errors. Only transport failures
  // should replace the server's own message with "Can't reach …".
  package var serverUnreachable: Bool {
    var cause: NSError? = self as NSError
    var seen = Set<ObjectIdentifier>()
    while let error = cause, seen.insert(ObjectIdentifier(error)).inserted {
      if error.domain == NSURLErrorDomain {
        switch URLError.Code(rawValue: error.code) {
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .timedOut,
          .networkConnectionLost, .notConnectedToInternet, .internationalRoamingOff,
          .callIsActive, .dataNotAllowed, .backgroundSessionWasDisconnected:
          return true
        default: return false
        }
      }
      if error.domain == NSPOSIXErrorDomain, let code = Int32(exactly: error.code) {
        switch code {
        case ENETDOWN, ENETUNREACH, ENETRESET, ECONNABORTED, ECONNRESET, ENOTCONN,
          ESHUTDOWN, ETIMEDOUT, ECONNREFUSED, EHOSTDOWN, EHOSTUNREACH, EPIPE:
          return true
        default: break
        }
      }
      cause = error.userInfo[NSUnderlyingErrorKey] as? NSError
    }
    return false
  }

  public func userFacingMessage() -> String {
    let message =
      (self as? any LocalizedError)?.errorDescription
      ?? (self as NSError).userInfo[NSLocalizedDescriptionKey] as? String
    if let message = nonblank(message) { return message }
    let name = String(describing: type(of: self))
    return name.isEmpty ? "unknown error" : name
  }
}
