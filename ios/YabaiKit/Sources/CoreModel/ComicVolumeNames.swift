// Port of ComicVolumeNames.kt. Keep behavior aligned with Android.
import Foundation

private let volumePattern = try? NSRegularExpression(pattern:
  #"^[vV](?:[oO][lL](?:[uU][mM][eE])?)?\.?[ \t\n\x0B\f\r]*([0-9]+(?:\.[0-9]+)?)$"#)
private let generatedPattern = try? NSRegularExpression(pattern:
  #"^(?:[cC][hH][aA][pP][tT][eE][rR]|[iI][sS][sS][uU][eE])[ \t\n\x0B\f\r]*#?[ \t\n\x0B\f\r]*([vV](?:[oO][lL](?:[uU][mM][eE])?)?\.?[ \t\n\x0B\f\r]*[0-9]+(?:\.[0-9]+)?)$"#)
public func comicVolumeNumber(_ issueNumber: String?) -> String? {
  issueNumber.flatMap { regexGroups(volumePattern, trimmed($0))?.dropFirst().first }
}
public func isGeneratedComicVolumeTitle(_ title: String) -> Bool {
  regexGroups(generatedPattern, trimmed(title)) != nil
}
public func comicVolumeLabel(_ volumeNumber: String) -> String { "Volume \(volumeNumber)" }
extension ComicMetadata {
  public func volumeNumber() -> String? {
    comicVolumeNumber(issueNumber)
      ?? issueTitle.flatMap { regexGroups(generatedPattern, trimmed($0))?.dropFirst().first }.flatMap(
        comicVolumeNumber)
  }
  public func ownIssueTitle() -> String? {
    guard let title = nonempty(issueTitle.map(trimmed)), !isGeneratedComicVolumeTitle(title) else {
      return nil
    }
    return title
  }
}

public func comicCountLabel(count: Int, volumes: Bool) -> String {
  let noun = volumes ? "volume" : "issue"
  return count == 1 ? "1 \(noun)" : "\(count) \(noun)s"
}

extension ReadableItem {
  public func seriesCountLabel() -> String? {
    issueCount.map {
      comicCountLabel(count: $0, volumes: comicMetadata?.issueTitle?.range(of: "volume", options: .literal) != nil)
    }
  }
}
