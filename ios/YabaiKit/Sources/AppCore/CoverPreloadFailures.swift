import CoreModel
import FeatureLibrary
import FeatureSettings
import Foundation

private let maxFailuresToShow = 8
private let maxVariantsToList = 3

extension Array where Element == RemoteCoverPreloadFailure {
  func toFailureUiItems() -> [CoverPreloadFailureUiItem] {
    groupedForPreloadUi(self, item: { $0.item }, variant: { $0.variant }) { group in
      distinctText(group.map { readableCoverFailureReason($0.reason) }).joined(separator: "; ")
    }
  }
}

extension Array where Element == RemoteCoverPreloadTarget {
  func toPendingFailureUiItems() -> [CoverPreloadFailureUiItem] {
    groupedForPreloadUi(self, item: { $0.item }, variant: { $0.variant }) { _ in "Retry pending." }
  }
}

private func groupedForPreloadUi<T>(
  _ values: [T], item: (T) -> ReadableItem, variant: (T) -> LibraryCoverImageVariant,
  reason: ([T]) -> String
) -> [CoverPreloadFailureUiItem] {
  var ids = ModelStringSet()
  var groups: [[UInt16]: [T]] = [:]
  for value in values {
    let id = item(value).id
    ids.insert(id)
    groups[textKey(id), default: []].append(value)
  }
  return ids.prefix(maxFailuresToShow).compactMap { id in
    guard let group = groups[textKey(id)], let first = group.first else { return nil }
    let variants = distinctText(group.map { String(describing: variant($0)) })
    return CoverPreloadFailureUiItem(
      title: item(first).coverPreloadFailureTitle(), variant: coverVariantSummary(variants), reason: reason(group))
  }
}

extension ReadableItem {
  fileprivate func coverPreloadFailureTitle() -> String {
    guard kind == .COMIC, let metadata = comicMetadata else { return title }
    let series = nonblank(metadata.series.map(trimmed))
    let label = nonblank(metadata.issueNumber.map(trimmed)).map { "Issue \($0)" }
    let issueTitle = nonblank(metadata.issueTitle.map(trimmed)).flatMap { candidate in
      [series, label].compactMap { $0 }.contains { caseInsensitiveCompare(candidate, $0) == 0 } ? nil : candidate
    }
    let parts = [series, label, issueTitle ?? nonblank(trimmed(title))].compactMap { $0 }
    return nonblank(distinctBy(parts) { textKey(rootLower($0)) }.joined(separator: " - ")) ?? title
  }
}

private func coverVariantSummary(_ variants: [String]) -> String {
  guard let first = variants.first else { return "cover" }
  if variants.count == 1 { return first }
  let preview = variants.prefix(maxVariantsToList).joined(separator: ", ")
  return "\(variants.count) variants (\(preview)\(variants.count > maxVariantsToList ? ", ..." : ""))"
}

private let jsonStatusRegex = try? NSRegularExpression(pattern: #""status"\s*:\s*(\d+)"#)
private let jsonTitleRegex = try? NSRegularExpression(pattern: #""title"\s*:\s*"([^"]+)""#)

private func readableCoverFailureReason(_ reason: String) -> String {
  let text = trimmed(reason)
  let fallback = "Remote cover request failed."
  if text.isEmpty { return fallback }
  guard literalPrefix(text, "{") else { return text }
  func capture(_ regex: NSRegularExpression?) -> String? {
    guard let match = regex?.firstMatch(in: text, range: NSRange(location: 0, length: text.utf16.count))
    else { return nil }
    return (text as NSString).substring(with: match.range(at: 1))
  }
  let parts = [capture(jsonStatusRegex), capture(jsonTitleRegex)].compactMap { $0 }
  return parts.isEmpty ? fallback : parts.joined(separator: " ")
}
