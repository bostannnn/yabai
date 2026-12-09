import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public func comicProgressBarDirection(
  readerMode: ComicReaderMode, readingDirection: ComicReadingDirection
) -> ComicReadingDirection { readerMode == .paged ? readingDirection : .ltr }
