// Port of ComicVolumeNames.kt. Keep behavior aligned with Android.
import Foundation

private let volumePattern =
  #"^[vV](?:[oO][lL](?:[uU][mM][eE])?)?\.?[ \t\n\x0B\f\r]*([0-9]+(?:\.[0-9]+)?)$"#
private let generatedPattern =
  #"^(?:[cC][hH][aA][pP][tT][eE][rR]|[iI][sS][sS][uU][eE])[ \t\n\x0B\f\r]*#?[ \t\n\x0B\f\r]*([vV](?:[oO][lL](?:[uU][mM][eE])?)?\.?[ \t\n\x0B\f\r]*[0-9]+(?:\.[0-9]+)?)$"#
public func comicVolumeNumber(_ issueNumber: String?) -> String? {
  issueNumber.flatMap { regexGroups(volumePattern, trimmed($0))?[1] }
}
public func isGeneratedComicVolumeTitle(_ title: String) -> Bool {
  regexGroups(generatedPattern, trimmed(title)) != nil
}
public func comicVolumeLabel(_ volumeNumber: String) -> String { "Volume \(volumeNumber)" }
extension ComicMetadata {
  public func volumeNumber() -> String? {
    comicVolumeNumber(issueNumber)
      ?? issueTitle.flatMap { regexGroups(generatedPattern, trimmed($0))?[1] }.flatMap(
        comicVolumeNumber)
  }
  public func ownIssueTitle() -> String? {
    guard let title = nonempty(issueTitle.map(trimmed)), !isGeneratedComicVolumeTitle(title) else {
      return nil
    }
    return title
  }
}
