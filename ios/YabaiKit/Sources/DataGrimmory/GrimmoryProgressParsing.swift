import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryProgressParsing.kt.

extension GrimmoryBookDto {
  public func toReadingProgress(item: ReadableItem) -> ReadingProgress? {
    let updated = toServerEpochMillisOrNull(lastReadTime)
    let place: ReadingProgress?
    switch item.format {
    case .EPUB:
      place = epubProgress?.toReadingProgress(itemId: item.id, updatedAtEpochMillis: updated)
    case .PDF:
      place = pdfProgress.flatMap {
        pageProgress(itemId: item.id, page: $0.page, percentage: $0.percentage, updated: updated)
      }
    case .CBZ, .CBR:
      place = cbxProgress.flatMap {
        pageProgress(itemId: item.id, page: $0.page, percentage: $0.percentage, updated: updated)
      }
    }
    let isRead =
      readStatus.flatMap { nonblank(trimmed($0)) }.map { caseInsensitiveCompare($0, "READ") == 0 }
      ?? true
    if let finished = toServerEpochMillisOrNull(dateFinished ?? dateFinishedSnake),
      place == nil || isRead
    {
      return ReadingProgress(
        itemId: item.id, locatorType: .PERCENT, percent: 1, isFinished: true,
        updatedAtEpochMillis: finished)
    }
    return place
  }
}
private func localPercent(_ value: Float?) -> Double? {
  value.map { clamped(Double($0 / 100), 0, 1) }
}
extension GrimmoryEpubProgressDto {
  fileprivate func toReadingProgress(itemId: String, updatedAtEpochMillis: Int64?)
    -> ReadingProgress?
  {
    let percent = localPercent(percentage)
    let normalizedCfi = cfi.map(trimmed).flatMap { $0.isEmpty || textEquals($0, "0") ? nil : $0 }
    if normalizedCfi == nil && (percent == nil || (percent ?? 0) <= 0) { return nil }
    var locator = normalizedCfi
    let existing = normalizedCfi.flatMap { try? GrimmoryJSON.parse(Data($0.utf8)) }
    if existing?["href"]?.text == nil || existing?["type"]?.text == nil, let href = nonblank(href) {
      var locations: [(String, GrimmoryJSON)] = []
      if let normalizedCfi { locations.append(("fragments", .array([.string(normalizedCfi)]))) }
      if let v = localPercent(contentSourceProgressPercent) {
        locations.append(("progression", .number(grimmoryFloatingJSON(String(v)))))
      }
      if let percent {
        locations.append(("totalProgression", .number(grimmoryFloatingJSON(String(percent)))))
      }
      // All constructed primitives are finite server JSON numbers and strings.
      locator = try? GrimmoryJSON.object([
        ("href", .string(href.toEncodedEpubHref())), ("type", .string("application/xhtml+xml")),
        ("locations", .object(locations)),
      ]).grimmoryWireJSON()
    }
    return ReadingProgress(
      itemId: itemId, locatorType: locator == nil ? .PERCENT : .CFI, cfi: locator, percent: percent,
      updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
private func pageProgress(itemId: String, page: Int?, percentage: Float?, updated: Int64?)
  -> ReadingProgress?
{
  let percent = localPercent(percentage)
  let index = page.map { max(0, Int(Int32(truncatingIfNeeded: $0) &- 1)) }
  if index == nil && percent == nil { return nil }
  return ReadingProgress(
    itemId: itemId, locatorType: index == nil ? .PERCENT : .PAGE, page: index, percent: percent,
    updatedAtEpochMillis: updated)
}
extension String {
  public func toEncodedEpubHref() -> String {
    let parts = split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
    let path = parts.first.map(String.init) ?? ""
    let fragment = parts.count > 1 ? parts.last.map(String.init) : nil
    return epubEncode(path, fragment: false)
      + (fragment.map { "#" + epubEncode($0, fragment: true) } ?? "")
  }
}
private func epubEncode(_ value: String, fragment: Bool) -> String {
  let bytes = Array(value.utf8)
  let allowed = Set(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=:@/".utf8)
  let hex = Set("0123456789abcdefABCDEF".utf8)
  var output = ""
  var i = 0
  while i < bytes.count {
    let b = bytes[i]
    if b == 37 && i + 2 < bytes.count && hex.contains(bytes[i + 1]) && hex.contains(bytes[i + 2]) {
      output += String(decoding: bytes[i...i + 2], as: UTF8.self)
      i += 3
    } else {
      output +=
        allowed.contains(b) || (fragment && b == 63)
        ? String(UnicodeScalar(b)) : String(format: "%%%02X", b)
      i += 1
    }
  }
  return output
}
