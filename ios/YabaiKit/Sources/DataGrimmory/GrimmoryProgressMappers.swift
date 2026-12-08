import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryProgressMappers.kt.

extension GrimmoryEpubProgressUpdate {
  public func toGenericProgressUpdate() -> GrimmoryProgressUpdate {
    GrimmoryProgressUpdate(
      bookId: bookId, bookFileId: bookFileId, bookType: "EPUB", positionData: cfi,
      positionHref: href, percent: percent, ttsPositionCfi: ttsPositionCfi)
  }
  public func toRequestDto() throws -> GrimmoryReadProgressRequestDto {
    try toGenericProgressUpdate().toRequestDto()
  }
}
extension GrimmoryProgressUpdate {
  public func toRequestDto() throws -> GrimmoryReadProgressRequestDto {
    guard let id = grimmoryLongOrNull(bookId) else {
      throw GrimmoryError("Grimmory bookId must be numeric: \(bookId)")
    }
    let fileId = bookFileId.flatMap(grimmoryLongOrNull)
    let percentage = Float(clamped(percent, 0, 1) * 100)
    let chapterPercent = contentSourceProgressPercent.map { Float(clamped($0, 0, 100)) }
    let finished: GrimmoryJSON? =
      isFinished
      ? updatedAtEpochMillis.map { .string(grimmoryInstant($0)) }
      : clearsFinishedState ? .null : nil
    return GrimmoryReadProgressRequestDto(
      bookId: id,
      fileProgress: fileId.map {
        GrimmoryBookFileProgressDto(
          bookFileId: $0, positionData: positionData, positionHref: positionHref,
          progressPercent: percentage, ttsPositionCfi: ttsPositionCfi,
          contentSourceProgressPercent: chapterPercent)
      },
      deprecatedEpubProgress: fileId == nil
        && bookType.map { caseInsensitiveCompare($0, "EPUB") == 0 } == true
        ? GrimmoryEpubProgressDto(
          cfi: positionData, href: positionHref, percentage: percentage,
          ttsPositionCfi: ttsPositionCfi, contentSourceProgressPercent: chapterPercent) : nil,
      deprecatedPdfProgress: fileId == nil
        && bookType.map { caseInsensitiveCompare($0, "PDF") == 0 } == true
        ? GrimmoryPdfProgressDto(
          page: positionData.flatMap(kotlinIntOrNull), percentage: percentage) : nil,
      deprecatedCbxProgress: fileId == nil
        && bookType.map { type in
          ["CBX", "CBZ", "CBR"].contains { caseInsensitiveCompare(type, $0) == 0 }
        } == true
        ? GrimmoryCbxProgressDto(
          page: positionData.flatMap(kotlinIntOrNull), percentage: percentage) : nil,
      dateFinished: finished)
  }
}
func grimmoryInstant(_ millis: Int64) -> String {
  let formatter = ISO8601DateFormatter()
  formatter.timeZone = TimeZone(secondsFromGMT: 0)
  formatter.formatOptions = [.withInternetDateTime]
  let seconds = millis / 1000 - (millis < 0 && millis % 1000 != 0 ? 1 : 0)
  let fraction = (millis % 1000 + 1000) % 1000
  let base = formatter.string(from: Date(timeIntervalSince1970: Double(seconds)))
  return fraction == 0 ? base : String(base.dropLast()) + String(format: ".%03lldZ", fraction)
}
