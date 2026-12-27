import CoreModel
import FeatureLibrary
import Foundation
import Testing

@testable import FeatureLibraryShelves

func shelfIssue(
  id: String, issueNumber: String, sourceType: SourceType = .KAVITA, series: String = "Akira",
  seriesKey: String? = "akira"
) -> ReadableItem {
  ReadableItem(
    id: "\(rootLower(sourceType.rawValue)):\(id)", sourceType: sourceType,
    libraryId: "\(rootLower(sourceType.rawValue)):library", remoteId: id, remoteFileType: seriesKey,
    title: "\(series) \(issueNumber)", format: .CBZ,
    comicMetadata: ComicMetadata(
      series: series, issueTitle: "Issue \(issueNumber)", issueNumber: issueNumber))
}
func shelfProgress(
  _ label: String = "Resume", fraction: Float, lastReadAt: Int64 = 0, isFinished: Bool = false
) -> ItemProgressSummary {
  ItemProgressSummary(
    label: label, fraction: fraction, lastReadAtEpochMillis: lastReadAt, isFinished: isFinished)
}
func shelfComic(_ id: String) -> ReadableItem {
  ReadableItem(
    id: "local:\(id)", sourceType: .LOCAL, libraryId: "local:library", remoteId: id,
    title: "Star Courier \(id)", format: .CBZ,
    comicMetadata: ComicMetadata(series: "Star Courier", issueNumber: id))
}
