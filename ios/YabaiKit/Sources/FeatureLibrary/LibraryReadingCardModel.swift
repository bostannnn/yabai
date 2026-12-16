import CoreModel
import Foundation

internal func libraryReadingCardLines(
  author: String?, progress: ItemProgressSummary?, footnote: String?, tall: Bool
) -> [String] {
  let place = footnote ?? (tall ? progress?.namedPlace() : progress?.shortPlace())
  let lines = [author, place].compactMap { $0 }
  if tall { return lines }
  let joined = lines.joined(separator: " · ")
  return joined.isEmpty ? [] : [joined]
}
internal func libraryReadingCardBarLabel(progress: ItemProgressSummary?, timeLeftMillis: Int64?)
  throws -> String
{
  guard let progress else { return "Not started" }
  return try [progress.percentLabel, timeLeftMillis.map(libraryReadingTimeLeftLabel)].compactMap {
    $0
  }.joined(separator: " · ")
}
internal func libraryReadingTimeLeftLabel(_ millis: Int64) -> String {
  let minutes = (millis &+ 30_000) / 60_000
  if minutes < 1 { return "Under a minute left" }
  if minutes < 60 { return "\(minutes) min left" }
  let hours = minutes / 60
  let rest = minutes % 60
  return rest == 0 || hours >= 10 ? "\((minutes &+ 30) / 60) h left" : "\(hours) h \(rest) min left"
}
internal func libraryReadingCardSegments(_ progress: ItemProgressSummary?) -> [Float]? {
  guard let progress else { return nil }
  let breaks: [Float]
  if !progress.chapterStarts.isEmpty {
    breaks = progress.chapterStarts.filter { $0 > 0.001 && $0 < 1 - Float(0.001) }
  } else {
    guard let pages = progress.pageCount, progress.chapterCount == nil, (2...30).contains(pages)
    else { return nil }
    breaks = (1..<pages).map { Float($0) / Float(pages) }
  }
  return breaks.isEmpty || breaks.count >= 30 ? nil : [0] + breaks + [1]
}
extension ItemProgressSummary {
  fileprivate func chapterLabel() -> String? {
    guard let chapter, let count = chapterCount, count > 0 else { return nil }
    return "Chapter \(chapter) of \(count)"
  }
  fileprivate func pageLabel() -> String? {
    guard let count = pageCount, count > 0 else { return nil }
    let page = clamped(
      currentPage ?? max(1, kotlinInt(Double(clamped(fraction, 0, 1) * Float(count)))), 1, count)
    return "Page \(page) of \(count)"
  }
  fileprivate func shortPlace() -> String? { chapterLabel() ?? pageLabel() }
  fileprivate func namedPlace() -> String? {
    guard let chapter = chapterLabel() else { return pageLabel() }
    let title = chapterTitle.map(trimmed).flatMap { text -> String? in
      if text.isEmpty
        || regexGroups(
          #"^(?:(?i:chapter|ch\.|part|section|глава|часть)[ \t\n\x0B\f\r]+)?(?:[0-9]+|[IVXLCDM]+)\.?$"#,
          text) != nil
      {
        return nil
      }
      if let number = self.chapter {
        let prefix = "Chapter \(number) · "
        if text.hasPrefix(prefix) {
          let name = trimmed(String(text.dropFirst(prefix.count)))
          return name.isEmpty ? nil : name
        }
      }
      return text
    }
    return title.map { "\(chapter) · \($0)" } ?? chapter
  }
}
