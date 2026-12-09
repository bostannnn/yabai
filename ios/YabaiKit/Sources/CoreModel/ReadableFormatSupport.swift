// Port of ReadableFormatSupport.kt. Keep behavior aligned with Android.
import Foundation

public let BookReaderFormats: ModelOrderedSet<FormatType> = [.EPUB, .PDF]
public let ComicReaderFormats: ModelOrderedSet<FormatType> = [.CBZ, .CBR]
public let AppReadableFormats = BookReaderFormats.union(ComicReaderFormats)
extension FormatType {
  public func isBookReaderFormat() -> Bool { BookReaderFormats.contains(self) }
  public func isComicReaderFormat() -> Bool { ComicReaderFormats.contains(self) }
}
public func toReadableFormatTypeOrNull(_ text: String?) -> FormatType? {
  guard var text = text.map(trimmed) else { return nil }
  if text.hasPrefix(".") { text.removeFirst() }
  switch rootUpper(text) {
  case "EPUB": return .EPUB
  case "PDF": return .PDF
  case "CBZ", "ZIP": return .CBZ
  case "CBR", "RAR": return .CBR
  default: return nil
  }
}
public func readableFormatFromTypeOrExtension(
  type: String?, extension: String?, fileName: String? = nil
) -> FormatType? {
  toReadableFormatTypeOrNull(type) ?? toReadableFormatTypeOrNull(`extension`)
    ?? toReadableFormatTypeOrNull(
      fileName.flatMap { name in
        name.lastIndex(of: ".").map { String(name[name.index(after: $0)...]) }
      })
}
