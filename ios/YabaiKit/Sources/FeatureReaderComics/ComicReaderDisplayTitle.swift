import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ComicReaderTitles: Hashable, Sendable, ModelCopying {
  public var title: String
  public var subtitle: String?
  public init(title: String, subtitle: String?) {
    self.title = title
    self.subtitle = subtitle
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.title, b.title) && a.subtitle.map(textKey) == b.subtitle.map(textKey)
  }
  public func hash(into h: inout Hasher) {
    h.combine(textKey(title))
    h.combine(subtitle.map(textKey))
  }
}

public func comicReaderTitles(item: ReadableItem) -> ComicReaderTitles {
  let metadata = item.comicMetadata
  let series = metadata?.series.flatMap { nonblank(trimmed($0)) }
  let issue = metadata?.issueNumber.flatMap { raw -> String? in
    let n = trimmed(raw)
    return !n.isEmpty && !literalPrefix(n, "-") && comicVolumeNumber(n) == nil ? n : nil
  }
  let volume =
    metadata?.volume.flatMap { nonblank(trimmed($0)) }.map(formatComicVolumeLabel)
    ?? metadata?.volumeNumber().map(comicVolumeLabel)
  let own = metadata?.ownIssueTitle()
  let file = nonblank(trimmed(item.title)).flatMap { title in
    isGeneratedComicVolumeTitle(title)
      || regexGroups("(?i)^chapter\\s+-[0-9]+(\\.[0-9]+)?$", title) != nil ? nil : title
  }
  let title =
    series.map { series in issue.map { "\(series) #\($0)" } ?? series } ?? own ?? file ?? item.title
  let writers = (metadata?.writers ?? []).compactMap { nonblank(trimmed($0)) }.prefix(2)
  let byline = nonblank(writers.joined(separator: ", "))
  return .init(
    title: title,
    subtitle: [own, volume, byline, file].compactMap { $0 }.first {
      caseInsensitiveCompare($0, title) != 0
    })
}
private func formatComicVolumeLabel(_ volume: String) -> String {
  if caseInsensitiveCompare(String(decoding: volume.utf16.prefix(3), as: UTF16.self), "vol") == 0
    || regexGroups("^(19|20)[0-9]{2}$", volume) != nil
  {
    return volume
  }
  return "Volume \(volume)"
}
