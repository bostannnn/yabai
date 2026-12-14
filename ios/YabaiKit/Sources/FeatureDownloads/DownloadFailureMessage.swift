import CoreModel
import Foundation

func downloadFailureMessage(_ error: any Error) -> String {
  if isStorageFull(error) { return "Not enough storage. Free up space and retry." }
  if let transport = error as? URLError {
    switch transport.code {
    case .badServerResponse, .zeroByteResource, .cannotDecodeContentData:
      return "The server didn’t return a complete book. Check the connection and retry."
    case .networkConnectionLost, .notConnectedToInternet, .timedOut:
      return "Download interrupted. Check your connection and retry."
    default: break
    }
  }
  let description = (error as? any LocalizedError)?.errorDescription
    ?? ((error as NSError).userInfo[NSLocalizedDescriptionKey] as? String)
  return nonblank(description) ?? "Unknown error"
}
