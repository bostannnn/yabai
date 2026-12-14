// Port of SourceTypeSupport.kt. Keep behavior aligned with Android.
import Foundation

extension SourceType {
  public func displayName() -> String {
    profile.displayName
  }
}
extension ReadableItem {
  public func printedPageCount() -> Int? {
    guard let pageCount, pageCount > 0, format == .EPUB, sourceType.profile.epubHasPrintedPageCount else { return nil }
    return pageCount
  }
}
