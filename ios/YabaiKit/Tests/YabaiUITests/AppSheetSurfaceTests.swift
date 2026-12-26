import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct AppSheetSurfaceTests {
    private func phone(_ height: AppSheetHeight, expanded: Bool = false, keyboard: CGFloat = 34) -> AppSheetMetrics {
        AppSheetMetrics(size: .init(width: 402, height: 874 - 62 - keyboard),
                        safe: .init(top: 62, leading: 0, bottom: keyboard, trailing: 0),
                        height: height, expanded: expanded, topInset: 0, width: 430, windowHeight: nil, maxHeight: nil)
    }

    @Test func windowBackdropIgnoresLateCallbacksFromThePreviousSheet() {
        let dim = AppSheetBackdrop()
        let filter = UUID(), sort = UUID()
        dim.show(filter)
        #expect(dim.step.opacity == AppSheetMetrics.dim)
        dim.follow(filter, depth: 0.5)
        #expect(dim.step.opacity == 0.11)
        dim.show(sort)
        dim.follow(filter, depth: 0.1)
        dim.turn(filter, side: true)
        dim.settle(filter)
        #expect(!dim.step.side)
        dim.hide(filter)
        #expect(dim.owner == sort)
        #expect(dim.step.opacity == AppSheetMetrics.dim)
        dim.hide(sort)
        #expect(dim.step.opacity == 0)
    }

    @Test func bottomExtendsOnlyUnderTheHomeIndicator() {
        let compact = phone(.content)
        #expect(!compact.side)
        #expect(compact.width == 402)
        #expect(compact.bottom == 34)
        #expect(compact.height(fitting: 398) == 398)
        #expect(compact.height(fitting: 1500) == 874 * 0.92)
        let keyboard = phone(.full, keyboard: 366)
        #expect(!keyboard.side)
        #expect(keyboard.bottom == 0)
        #expect(keyboard.maximum == 446)
        #expect(AppSheetMetrics.dim == 0.22)
    }

    @Test func nestedPresentationsOnlyMoveAndDimTheirOwnUnderlay() {
        let page = AppSheetBackdrop(), panel = AppSheetBackdrop()
        let first = UUID(), second = UUID()
        page.show(first)
        panel.show(second, side: true)
        panel.follow(second, depth: AppSheetMotion.depth(offset: 200, height: 400))
        #expect(panel.step == AppSheetStep(depth: 0.5, side: true, moves: true))
        #expect(panel.step.opacity == 0.11)
        #expect(page.step.opacity == 0.22)
        panel.hide(second)
        #expect(panel.step.opacity == 0)
        #expect(page.owner == first)
        #expect(AppSheetMotion.depth(offset: 500, height: 400) == 0)
        #expect(AppSheetMotion.depth(offset: -10, height: 400) == 1)
    }

    @Test func readerSettingsAndContentsUseThePhysicalWindow() {
        let text = phone(.settings)
        #expect(text.height(fitting: 520) == 520)
        #expect(text.height(fitting: 200) == 874 * 0.42)
        #expect(text.height(fitting: 900) == 874 * 0.61)
        #expect(phone(.contents).height(fitting: 900) == 874 * 0.73)
        #expect(phone(.full).minimum == phone(.halfToFull, expanded: true).minimum)
        #expect(phone(.contentToFull).height(fitting: 200) == 200)
        #expect(phone(.contentToFull).height(fitting: 1000) == 437)
    }

    @Test func tabletPanelRespectsTheHeaderAndSafeArea() {
        let wide = AppSheetMetrics(size: .init(width: 760, height: 970),
            safe: .init(top: 28, leading: 0, bottom: 20, trailing: 0), height: .settings,
            expanded: false, topInset: 80, width: 430, windowHeight: nil, maxHeight: nil)
        #expect(wide.side)
        #expect(wide.width == 430)
        #expect(wide.minimum == 890 && wide.maximum == 890)
        #expect(wide.bottom == 0)
    }

    @Test func wideTopTrailingCardsFitInsteadOfStretchingToTheBottom() {
        let card = AppSheetMetrics(size: .init(width: 940, height: 640), safe: .init(),
            height: .reader, expanded: false, topInset: 80, width: 395,
            windowHeight: 640, maxHeight: nil, placement: .topEnd)
        #expect(card.side)
        #expect(card.width == 395)
        #expect(card.height(fitting: 280) == 280)
        #expect(card.height(fitting: 900) == 560)
    }

    @Test func grabberFollowsAnUpwardDragAndReversalBeforeRelease() {
        let sheet = phone(.contentToFull)
        var drag = AppSheetDrag()
        let rest = sheet.maximum
        for distance: CGFloat in [-4, -48, -164, -100, -12, 0, 40] {
            drag.track(distance, header: distance == -4, atTop: false)
            let live = sheet.liveHeight(fitting: 1000, expansion: 0,
                                        lift: drag.lift(expandable: true, expanded: false))
            #expect(live - drag.offset == rest - distance)
        }
        #expect(!drag.shouldDismiss(velocity: 0))
    }

    @Test func collapsingThePanelDoesNotMoveOrLightenTheBackdrop() {
        let sheet = phone(.halfToFull)
        var drag = AppSheetDrag()
        drag.track(166, header: true, atTop: false, collapse: sheet.full - sheet.maximum)
        let lift = drag.lift(expandable: true, expanded: true)
        #expect(sheet.liveHeight(fitting: 0, expansion: 1, lift: lift) == sheet.full - 166)
        #expect(drag.offset == 0)
        #expect(sheet.liveHeight(fitting: 0, expansion: 1, lift: -1000) == sheet.minimum)
        #expect(sheet.liveHeight(fitting: 0, expansion: 0, lift: 1000) == sheet.full)
    }

    @Test func expansionNeverAddsEmptySpaceBelowTheBody() {
        let fit = phone(.contentToFull)
        #expect(fit.liveHeight(fitting: 388, expansion: 1, lift: 0) == 388)
        #expect(fit.liveHeight(fitting: 388, expansion: 0, lift: 155) == 388)
        #expect(fit.liveHeight(fitting: 515, expansion: 1, lift: 0) == 515)
        #expect(fit.liveHeight(fitting: 1000, expansion: 1, lift: 0) == fit.full)
    }

    @Test func expandedGrabberTracksTheWholePullAndReversalAcrossBothHeights() {
        for height: AppSheetHeight in [.contents, .halfToFull, .contentToFull] {
            let sheet = phone(height)
            let natural: CGFloat = height == .contentToFull ? 550 : 1000
            let start = sheet.liveHeight(fitting: natural, expansion: 1, lift: 0)
            let collapse = start - sheet.maximum
            var drag = AppSheetDrag()
            for distance: CGFloat in [4, 80, 146, 260, 440, 620, 480, 200, 80, 0] {
                drag.track(distance, header: true, atTop: false, collapse: distance == 4 ? collapse : 0)
                let live = sheet.liveHeight(fitting: natural, expansion: 1,
                                            lift: drag.lift(expandable: true, expanded: true))
                #expect(abs(live - drag.offset - (start - distance)) < 0.001)
                let outcome = drag.release(expandable: true, expanded: true, predicted: distance,
                                           velocity: 0, disabled: false)
                if distance == 620 { #expect(outcome == .dismiss) }
                if distance == 80 { #expect(outcome == .settle(false)) }
                if distance == 0 { #expect(outcome == .settle(true)) }
            }
        }
    }

    @Test func shortFlickCollapsesAndReversalCancelsDismissal() {
        var drag = AppSheetDrag()
        drag.track(83, header: true, atTop: false, collapse: 166)
        #expect(drag.release(expandable: true, expanded: true, predicted: 500,
                             velocity: 1600, disabled: false) == .settle(false))
        drag.track(300, header: true, atTop: false)
        #expect(drag.release(expandable: true, expanded: true, predicted: 25,
                             velocity: -1600, disabled: false) == .settle(true))
    }

    @Test func blockedDismissalSettlesInsteadOfHoldingTheLastPosition() {
        for header in [true, false] {
            var drag = AppSheetDrag()
            drag.track(180, header: header, atTop: true)
            #expect(drag.release(expandable: false, expanded: false, predicted: 240,
                                 velocity: 1300, disabled: true) == .settle(false))
            #expect(drag.release(expandable: false, expanded: false, predicted: 240,
                                 velocity: 1300, disabled: false) == .dismiss)
        }
    }

    @Test func scrollContentCannotTakeOverTheGrabberAndViceVersa() {
        var drag = AppSheetDrag()
        drag.track(56, header: false, atTop: false)
        drag.track(90, header: true, atTop: false)
        #expect(drag.offset == 0)
        drag.track(105, header: false, atTop: true)
        #expect(drag.offset == 15)
        #expect(drag.lift(expandable: true, expanded: false) == 0)
    }
}
