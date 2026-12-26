import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryProgressTest {
  @Test("percentages round as the readers do") func percentagesRoundAsTheReadersDo() throws {
    #expect(try ItemProgressSummary(label: "", fraction: 78 / 202).percentLabel == "39%")
    #expect(try ItemProgressSummary(label: "", fraction: 0).percentLabel == "0%")
    #expect(try ItemProgressSummary(label: "", fraction: 1).percentLabel == "100%")
  }
}

extension LibraryProgressTest {
  @Test func onlyOpenedIsNotInProgress() {
    let absent: ItemProgressSummary? = nil
    #expect(absent.readingStatus() == .NOT_STARTED)
    func status(_ fraction: Float, _ page: Int? = nil, _ count: Int? = nil, read: Bool = false) -> LibraryReadingStatus {
      Optional(ItemProgressSummary(label: "", fraction: fraction, currentPage: page, pageCount: count,
                                   isFinished: read)).readingStatus()
    }
    #expect(status(0.006) == .NOT_STARTED)
    #expect(status(0.125, 1, 8) == .NOT_STARTED)
    #expect(status(0.01) == .IN_PROGRESS)
    #expect(status(0.25, 2, 8) == .IN_PROGRESS)
    #expect(status(0.9995) == .FINISHED)
    #expect(status(1, 1, 1) == .FINISHED)
    #expect(status(0.125, 1, 8, read: true) == .FINISHED)
  }

  @Test func seriesInProgressFromFirstReadIssueToLast() {
    let read = ItemProgressSummary(label: "", fraction: 0.9995)
    let opened = ItemProgressSummary(label: "", fraction: 0.125, currentPage: 1, pageCount: 8)
    let halfway = ItemProgressSummary(label: "", fraction: 0.25, currentPage: 2, pageCount: 8)
    #expect(seriesReadingStatus([nil, opened]) == .NOT_STARTED)
    #expect(seriesReadingStatus([read, nil]) == .IN_PROGRESS)
    #expect(seriesReadingStatus([halfway, nil]) == .IN_PROGRESS)
    #expect(seriesReadingStatus([read, read]) == .FINISHED)
    #expect(seriesReadingStatus([]) == .FINISHED)
  }
}
