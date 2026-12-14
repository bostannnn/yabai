import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubDockProgressTest {

    @Test("the last page reads 100 percent though Readium stops short of 1")
    func test1() throws {
        let progress = epubDockProgress(progress: 0.986, position: 73, pageCount: 73)
        #expect(progress == 1)
        #expect(try buildEpubPercentLabel(progress) == "100%")
    }
    @Test("a page before the last never rounds up to 100 percent")
    func test2() throws {
        #expect(try buildEpubPercentLabel(epubDockProgress(progress: 0.997, position: 72, pageCount: 73)) == "99%")
    }
    @Test("earlier pages keep their progression")
    func test3() throws {
        #expect(epubDockProgress(progress: 0.29, position: 22, pageCount: 73) == 0.29)
    }
    @Test("without known pages the progression shows as it is")
    func test4() throws {
        #expect(epubDockProgress(progress: 1, position: 0, pageCount: 0) == 1)
        #expect(epubDockProgress(progress: 0.4, position: 12, pageCount: 0) == 0.4)
    }
}
