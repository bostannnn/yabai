import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public func comicReadingDirectionLabel(direction: ComicReadingDirection) -> String {
  direction.wordsLabel
}
public func comicPageFitLabel(fitMode: ComicPageFitMode) -> String {
  switch fitMode {
  case .FitPage: "Screen"
  case .FitWidth: "Width"
  case .FitHeight: "Height"
  }
}
public let ComicsPreferencesSheetTag = "comics-preferences-sheet"
