import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubBookEndTest {

    @Test("a paginated book ends on the last page of its last resource, not where its last position starts")
    func test1() throws {
        #expect(!isEpubBookEnd(isLastResource: true, isScrollMode: false, pageIndex: 1, totalPages: 4, scrolledToResourceEnd: nil))
        #expect(isEpubBookEnd(isLastResource: true, isScrollMode: false, pageIndex: 3, totalPages: 4, scrolledToResourceEnd: nil))
        #expect(!isEpubBookEnd(isLastResource: false, isScrollMode: false, pageIndex: 3, totalPages: 4, scrolledToResourceEnd: nil))
        #expect(!isEpubBookEnd(isLastResource: true, isScrollMode: false, pageIndex: 0, totalPages: nil, scrolledToResourceEnd: nil))
    }
    @Test("a scrolled book ends when the last resource is scrolled to the bottom")
    func test2() throws {
        #expect(!isEpubBookEnd(isLastResource: true, isScrollMode: true, pageIndex: 0, totalPages: 1, scrolledToResourceEnd: false))
        #expect(isEpubBookEnd(isLastResource: true, isScrollMode: true, pageIndex: 0, totalPages: 1, scrolledToResourceEnd: true))
        #expect(!isEpubBookEnd(isLastResource: false, isScrollMode: true, pageIndex: 0, totalPages: 1, scrolledToResourceEnd: true))
    }
}
