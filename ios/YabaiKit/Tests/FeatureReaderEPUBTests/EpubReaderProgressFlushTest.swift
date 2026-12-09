import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubReaderProgressFlushTest {
    private let storedProgress = ReaderProgressSnapshot(itemId: "grimmory:item:7", locatorType: .CFI, page: 40, cfi: #"{"href":"chapter-3.xhtml"}"#, percent: 0.4, syncState: .CLEAN, updatedAtEpochMillis: 100)
    @Test("a book that never opened does not re-save its stored progress")
    func test1() throws {
        #expect(!shouldFlushEpubReaderProgress(navigatorShowedBook: false, restoreProgressSnapshot: storedProgress, currentLocator: nil, currentPage: 40, currentProgress: 0.4))
    }
    @Test("a shown book saves its position on close")
    func test2() throws {
        #expect(shouldFlushEpubReaderProgress(navigatorShowedBook: true, restoreProgressSnapshot: storedProgress, currentLocator: nil, currentPage: 41, currentProgress: 0.41))
    }
    @Test("a shown book with no position saves nothing")
    func test3() throws {
        #expect(!shouldFlushEpubReaderProgress(navigatorShowedBook: true, restoreProgressSnapshot: nil, currentLocator: nil, currentPage: 0, currentProgress: 0))
    }
}
