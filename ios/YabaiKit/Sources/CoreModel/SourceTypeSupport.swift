// Port of SourceTypeSupport.kt. Keep behavior aligned with Android.
import Foundation

extension SourceType {
  public func displayName() -> String {
    switch self {
    case .KAVITA: "Kavita"
    case .STUMP: "Stump"
    case .GRIMMORY: "Grimmory"
    case .LOCAL: "Local"
    }
  }
}
extension ReadableItem {
  public func printedPageCount() -> Int? {
    guard let pageCount, pageCount > 0, format == .EPUB, sourceType == .GRIMMORY else { return nil }
    return pageCount
  }
}
