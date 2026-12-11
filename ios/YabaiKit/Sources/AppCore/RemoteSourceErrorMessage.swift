import CoreModel
import Foundation

extension Error {
  public func userFacingMessage() -> String {
    let message =
      (self as? any LocalizedError)?.errorDescription
      ?? (self as NSError).userInfo[NSLocalizedDescriptionKey] as? String
    if let message = nonblank(message) { return message }
    let name = String(describing: type(of: self))
    return name.isEmpty ? "unknown error" : name
  }
}
