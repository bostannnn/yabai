import SwiftUI
import Testing
@testable import FeatureReaderCore

struct ReaderPreviewTransformTest {
    private let phone = CGSize(width: 400, height: 800)

    @Test func compactPageHasEightDpAboveAndBelowIt() {
        let preview = readerPreviewTransform(window: phone, safeArea: .init(), landscape: false, sheet: 488, page: phone)
        #expect(preview.center == CGPoint(x: 200, y: 156))
        #expect(abs(preview.scale * 800 - 296) < 0.001)
    }

    @Test func blackBarsAroundThePageDoNotShrinkItsPreview() {
        let single = readerPreviewTransform(window: phone, safeArea: .init(), landscape: false,
                                            sheet: 488, page: CGSize(width: 400, height: 600))
        #expect(abs(single.scale - 296 / 600) < 0.0001)
        let pair = readerPreviewTransform(window: phone, safeArea: .init(), landscape: false,
                                          sheet: 488, page: CGSize(width: 400, height: 300))
        #expect(abs(pair.scale - 384 / 400) < 0.0001)
    }

    @Test func portraitUsesTheMeasuredSheetAndTopSafeArea() {
        let preview = readerPreviewTransform(window: phone, safeArea: .init(top: 52, bottom: 34),
                                            landscape: false, sheet: 520, page: phone)
        #expect(preview.center == CGPoint(x: 200, y: 166))
        #expect(preview.scale == 212 / CGFloat(800))
    }

    @Test func landscapeReservesTheTrailingPanelAndBothSafeEdges() {
        let size = CGSize(width: 852, height: 393)
        let safe = ReaderFrameInsets(bottom: 21, leading: 59, trailing: 59)
        let preview = readerPreviewTransform(window: size, safeArea: safe, landscape: true, sheet: 240, page: size)
        #expect(preview.center == CGPoint(x: 246, y: 186))
        #expect(preview.scale == 358 / CGFloat(852))
        let tall = readerPreviewTransform(window: size, safeArea: safe, landscape: true, sheet: 0, page: phone)
        #expect(tall.scale == 356 / CGFloat(800))
    }

    @Test func neverEnlargesOrInvertsAndEmptyInputStaysInPlace() {
        let small = CGSize(width: 100, height: 100)
        #expect(readerPreviewTransform(window: phone, safeArea: .init(), landscape: false, sheet: 400, page: small).scale == 1)
        #expect(readerPreviewTransform(window: phone, safeArea: .init(), landscape: false, sheet: 799, page: small).scale == 0)
        for (window, page) in [(CGSize.zero, phone), (phone, CGSize.zero)] {
            let result = readerPreviewTransform(window: window, safeArea: .init(), landscape: false, sheet: 400, page: page)
            #expect(result.scale == 1)
            #expect(result.center == CGPoint(x: window.width / 2, y: window.height / 2))
        }
    }

    @Test func settingsHeightFollowsTypeAndHonoursTheSlotLimit() {
        let tall = ReaderPanelSlot(sheetMaxHeight: 700, topBarInset: 52, windowHeight: 1000)
        #expect(tall.settings(for: .large) == .init(sheetMaxHeight: 516, topBarInset: 52, windowHeight: 1000))
        #expect(tall.settings(for: .xLarge).sheetMaxHeight == 700)
        let short = ReaderPanelSlot(sheetMaxHeight: 500, windowHeight: 800)
        #expect(short.settings(for: .medium).sheetMaxHeight == 488)
        #expect(short.settings(for: .accessibility5) == short)
        #expect(readerDockBottom(.init(bottom: 34)) == 22)
        #expect(readerDockBottom(.init(bottom: 44)) == 29)
    }
}
