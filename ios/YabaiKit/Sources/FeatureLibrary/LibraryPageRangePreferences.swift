import CoreModel
import Foundation

internal func encodeLibraryPageRange(range: LibraryPageRange?) -> String? {
  guard let range, !range.keepsEverything else { return nil }
  return
    "\(range.min.map(String.init) ?? ""):\(range.max.map(String.init) ?? ""):\(range.includeUnknown ? 1 : 0)"
}
internal func decodeLibraryPageRange(value: String?) -> LibraryPageRange? {
  if let value, textEquals(value, "::0") { return LibraryPageRange(includeUnknown: false) }
  guard let parts = value?.components(separatedBy: ":"), parts.count == 3 else { return nil }
  let low = kotlinIntOrNull(parts[0]).flatMap { $0 >= 0 ? $0 : nil }
  let high = kotlinIntOrNull(parts[1]).flatMap { $0 >= 0 ? $0 : nil }
  guard low != nil || high != nil else { return nil }
  return LibraryPageRange(min: low, max: high, includeUnknown: textEquals(parts[2], "1"))
}
