import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct AppSheetMotionTests {
    private final class Surface: AppSheetUnderlay {
        var step = AppSheetStep()
        var last: AppSheetStep.Animation?
        func apply(_ step: AppSheetStep, animation: AppSheetStep.Animation?) {
            self.step = step
            last = animation
        }
    }

    @Test func topClearsClockAndSideKeepsLeadingEdge() {
        let size = CGSize(width: 400, height: 800)
        let bottom = AppSheetMotion(side: false)
        let plain = bottom.page(depth: 1, size: size)
        #expect(plain.m11 == 0.925 && plain.m22 == 0.925 && plain.m42 == 4)
        let clock = bottom.page(depth: 1, size: size, statusBar: 62)
        #expect(abs((1 - clock.m22) * size.height / 2 + clock.m42 - 62) < 0.001)
        let wide = AppSheetMotion(side: true).page(depth: 1, size: size, statusBar: 62)
        #expect(wide.m11 == 0.955 && wide.m42 == 0)
        #expect(abs(wide.m41 + 9) < 0.001)
        #expect(AppSheetMotion.corner(depth: 0.125) == 0.5)
        #expect(AppSheetMotion.corner(depth: 0.25) == 1)
        #expect(AppSheetMotion.corner(depth: 1) == 1)
    }

    @Test func lowerPanelStepsAroundItsOwnMiddleAndHeaderLeads() {
        let bottom = AppSheetMotion(side: false), side = AppSheetMotion(side: true)
        let full = bottom.coveredSheet(depth: 1)
        #expect(full.m11 == 0.94 && full.m42 == -16)
        let half = bottom.coveredSheet(depth: 0.5, centerFromHost: CGPoint(x: 0, y: 200))
        #expect(half.m11 == 0.97 && half.m42 == -2)
        let wide = side.coveredSheet(depth: 1)
        #expect(wide.m11 == 0.97 && wide.m41 == -46 && wide.m42 == 0)
        #expect(bottom.blockDelay == CGSize(width: 0, height: 76))
        #expect(side.blockDelay == CGSize(width: 74, height: 0))
        #expect(AppSheetMotion.blockOpacity(late: 1) == 0)
        #expect(abs(AppSheetMotion.blockOpacity(late: 0.5) - 0.425) < 0.001)
        #expect(AppSheetMotion.blockOpacity(late: 0) == 1)
    }

    @Test func pictureLeavesAtTheCriticalSpringCrossing() {
        let spring = AppSheetMotion.leave
        let omega = sqrt(125.0)
        for share: CGFloat in [0.2, 0.5, 0.95] {
            for velocity: CGFloat in [0, 3, 18] {
                let t = spring.time(covering: share, velocity: velocity)
                let left = (1 + (omega - velocity) * t) * exp(-omega * t)
                #expect(abs(1 - left - share) < 0.00001)
            }
            #expect(spring.time(covering: share, velocity: 3) < spring.time(covering: share))
        }
    }

    @Test func newSheetTakesOverDuringExitAndSettlesAfterFollowing() {
        let surface = Surface(), backdrop = AppSheetBackdrop()
        backdrop.underlay = surface
        let a = UUID(), b = UUID()
        backdrop.show(a)
        backdrop.hide(a, velocity: 3)
        #expect(surface.last == .spring(AppSheetMotion.leave, velocity: 3))
        backdrop.show(b)
        #expect(surface.last == .spring(AppSheetMotion.arrive))
        backdrop.turn(b, side: true)
        backdrop.follow(b, depth: 0.4)
        backdrop.settle(a)
        backdrop.hide(a)
        #expect(surface.last == nil && surface.step.travel == 0.4 && surface.step.side)
        backdrop.settle(b)
        #expect(surface.last == .spring(AppSheetMotion.settle) && surface.step.travel == 1)
    }

    @Test func stillUntilDismissed() {
        for reason in 0...4 {
            let moves = AppSheetStep.pageMoves(bookOpen: reason == 0, highContrast: reason == 1,
                                               increasedContrast: reason == 2, reduced: reason == 3)
            #expect(moves == (reason == 4))
        }
        let backdrop = AppSheetBackdrop(), id = UUID(), surface = Surface()
        backdrop.underlay = surface
        backdrop.allowsMovement = false
        backdrop.show(id)
        backdrop.allowsMovement = true
        backdrop.turn(id, side: true)
        backdrop.follow(id, depth: 0.5)
        #expect(surface.step.travel == 0 && surface.step.opacity == 0.11)
        backdrop.settle(id)
        #expect(surface.step.travel == 0 && surface.step.opacity == 0.22)
        backdrop.hide(id)
        backdrop.show(id, moves: false)
        #expect(surface.step.travel == 0)
        backdrop.hide(id)
        backdrop.show(id, fades: true)
        #expect(surface.last == .fade && surface.step.travel == 0 && AppSheetMotion.fade == 0.16)
        backdrop.hide(id)
        #expect(surface.last == .fade)
        backdrop.show(id)
        #expect(surface.step.travel == 1)
    }

    @Test func aSettingStillsAnOpenSheet() {
        let backdrop = AppSheetBackdrop(), id = UUID(), surface = Surface()
        backdrop.underlay = surface
        backdrop.show(id)
        #expect(surface.step.travel == 1)
        backdrop.restrain()
        #expect(surface.last == nil && surface.step.travel == 0 && surface.step.opacity == 0.22)
        backdrop.follow(id, depth: 0.5)
        #expect(surface.step.travel == 0 && surface.step.opacity == 0.11)
        backdrop.hide(id)
        #expect(surface.last == .fade && surface.step.opacity == 0)
        backdrop.show(id)
        #expect(surface.step.travel == 1)
    }

    @Test func sideFlickDistanceAndReversal() {
        var drag = AppSheetDrag()
        drag.trackSide(20)
        #expect(!drag.leavesSide(width: 400, velocity: 100))
        #expect(drag.leavesSide(width: 400, velocity: 700))
        drag.trackSide(160)
        #expect(drag.leavesSide(width: 400, velocity: 0))
        #expect(!drag.leavesSide(width: 400, velocity: -300))
        drag.trackSide(-200)
        #expect(drag.offset == -24)
        #expect(AppSheetMotion.depth(offset: drag.offset, height: 400) == 1)
    }

    @Test func darkAndPaperGrounds() throws {
        let paper = try #require(LoopColors.palettes[.paper])
        let dark = try #require(LoopColors.palettes[.graphite])
        let env = EnvironmentValues()
        #expect(dark.behindPage.resolve(in: env) == Color.black.resolve(in: env))
        let behind = paper.behindPage.resolve(in: env)
        #expect(behind.red < paper.background.resolve(in: env).red && behind.red > 0.5)
        #expect(behind.red > behind.blue && behind.opacity == 1)
    }
}
