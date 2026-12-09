import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public func savedComicReaderPage(progress: ReaderProgressSnapshot?) -> Int? {
  hasRestorableComicReaderPosition(progress) ? progress?.page : nil
}
public func effectiveComicReaderPreferences(
  session: ReaderSessionSnapshot?, progress: ReaderProgressSnapshot?
) -> ComicReaderPreferencesSnapshot? {
  guard var p = restoreComicReaderPreferences(session: session) else { return nil }
  let belongs =
    p.resumeProgressPage.map { $0 == progress?.page } ?? p.resumeAnchorPage.map {
      $0 == progress?.page
    } ?? true
  if !hasRestorableComicReaderPosition(progress) || !belongs {
    p.resumeAnchorPage = nil
    p.resumeSegment = nil
    p.resumeScrollOffsetRatio = nil
    p.resumeProgressPage = nil
  }
  return p
}
private func hasRestorableComicReaderPosition(_ progress: ReaderProgressSnapshot?) -> Bool {
  guard let progress else { return false }
  return !progress.isExplicitUnreadReset && progress.locatorType == .PAGE && progress.page != nil
}
