import CoreModel
import CoreNetwork
// Port of KavitaChapterTitleSupport.kt.
import Foundation

func preferredKavitaIssueTitle(explicitTitle: String?, volumeName: String?) -> String? {
  normalizedChapterTitle(explicitTitle) ?? volumeTitle(volumeName)
}
extension KavitaChapterInfoDto {
  func preferredKavitaIssueTitleFallback(volumeName: String?) -> String? {
    normalizedChapterTitle(chapterTitle) ?? archiveTitle(title) ?? normalizedChapterTitle(title)
      ?? volumeTitle(volumeName)
      ?? (pageDimensions ?? []).compactMap { archiveTitle($0.fileName) }.first
  }
}
private func normalizedChapterTitle(_ value: String?) -> String? {
  guard let value = nonblank(value.map(trimmed)) else { return nil }
  if let groups = regexGroups("(?i)^chapter[ \\t\\n\\x0B\\f\\r]+(-?[0-9]+(?:\\.[0-9]+)?)$", value),
    let token = groups.dropFirst().first, !isValidKavitaChapterToken(token: token)
  {
    return nil
  }
  return value
}
private func volumeTitle(_ value: String?) -> String? {
  guard let value = nonblank(value.map(trimmed)) else { return nil }
  return literalPrefix(rootLower(value), "vol") ? value : "Volume \(value)"
}
private func archiveTitle(_ value: String?) -> String? {
  guard let normalized = nonblank(value.map(trimmed)) else { return nil }
  let slash = normalized.range(of: "/", options: [.literal, .backwards])
  let afterSlash = slash.map { String(normalized[$0.upperBound...]) } ?? normalized
  // Kotlin intentionally uses the ORIGINAL normalized path when no backslash is present.
  let backslash = afterSlash.range(of: "\\", options: [.literal, .backwards])
  let leaf = trimmed(backslash.map { String(afterSlash[$0.upperBound...]) } ?? normalized)
  guard let dot = leaf.range(of: ".", options: [.literal, .backwards]) else { return nil }
  let ext = rootLower(String(leaf[dot.upperBound...]))
  guard
    ["cbz", "cbr", "cb7", "cbt", "zip", "rar", "7z", "pdf", "epub"].contains(where: {
      textEquals($0, ext)
    })
  else { return nil }
  return nonblank(trimmed(String(leaf[..<dot.lowerBound])))
}
func isValidKavitaChapterToken(token: String) -> Bool {
  guard let number = Double(trimmed(token)) else { return true }
  return !(number < 0 || abs(number) > 10_000)
}

func kavitaIssueNumber(range: String?, number: String?, volumeName: String?) -> String? {
  for token in [range, number].compactMap(nonblank) where isValidKavitaChapterToken(token: token) {
    return token
  }
  guard let volumeName,
    let volume = regexGroups(
      #"(?i)^(?:v(?:ol(?:ume)?)?\.?[ \t\n\x0B\f\r]*)?([0-9]+(?:\.[0-9]+)?)$"#,
      trimmed(volumeName))?.dropFirst().first,
    isValidKavitaChapterToken(token: volume)
  else { return nil }
  return "v\(volume)"
}
