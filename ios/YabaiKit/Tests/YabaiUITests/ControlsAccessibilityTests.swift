import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct ControlsAccessibilityTests {
    @Test func singleActionRowsIncludeVisibleStatusWithoutSwallowingOtherControls() {
        let link = AppSettingsRow("Sync", supporting: "Waiting", value: "12", onClick: {})
        #expect(link.actionLabel == "Sync, Waiting, 12")
        let plain = AppSettingsRow("Version", supporting: "1.0")
        #expect(plain.actionLabel == nil)
        let retry = AppSettingsRow("Failures", onClick: {}, trailing: { AppTextButton("Retry") {} })
        #expect(retry.actionLabel == nil)
        let preview = AppSettingsRow("Theme", onClick: {}, buttonLabel: "Theme, Paper", trailing: { Color.clear })
        #expect(preview.actionLabel == "Theme, Paper")
    }

    @Test func reorderUsesCurrentMembershipBeforeLayoutAndAfterHidingAnItem() {
        var moved: [Int] = []
        let state = AppReorderState { _, to in moved.append(to) }
        #expect(state.accessibilityMove(index: 1, delta: -1, count: 3))
        #expect(state.accessibilityMove(index: 1, delta: 1, count: 3))
        #expect(!state.accessibilityMove(index: 0, delta: -1, count: 3))
        state.updateBounds(index: 2, top: 120, height: 60)
        #expect(!state.accessibilityMove(index: 1, delta: 1, count: 2))
        #expect(!state.accessibilityMove(index: 2, delta: -1, count: 2))
        state.onDragStart(index: 1)
        #expect(!state.accessibilityMove(index: 1, delta: -1, count: 2))
        #expect(moved == [0, 2])
    }

    @Test func sliderPhysicalKeysMirrorOnlyHorizontalMovement() {
        #expect(appSliderDelta(key: .rightArrow, steps: 3, direction: .leftToRight) == 0.25)
        #expect(appSliderDelta(key: .rightArrow, steps: 3, direction: .rightToLeft) == -0.25)
        #expect(appSliderDelta(key: .leftArrow, steps: 0, direction: .rightToLeft) == 0.01)
        #expect(appSliderDelta(key: .upArrow, steps: 0, direction: .rightToLeft) == 0.01)
        #expect(appSliderDelta(key: .downArrow, steps: 0, direction: .leftToRight) == -0.01)
        #expect(appSliderDelta(key: .escape, steps: 0, direction: .leftToRight) == nil)
    }

    @Test func sliderWaitsForDirectionAndNeverReclaimsScrolling() {
        let start = CGPoint(x: 10, y: 10)
        let tap = SliderScrub.direction(.undecided, from: start, to: CGPoint(x: 11, y: 12))
        #expect(tap == .undecided)
        let scroll = SliderScrub.direction(tap, from: start, to: CGPoint(x: 13, y: 25))
        #expect(scroll == .vertical)
        #expect(SliderScrub.direction(scroll, from: start, to: CGPoint(x: 40, y: 25)) == .vertical)
        #expect(SliderScrub.direction(tap, from: start, to: CGPoint(x: 40, y: 12)) == .horizontal)
    }

    @Test func enlargedKitTypeGrowsControlsAndStacksChoices() throws {
        func height(_ view: some View, scale: CGFloat) throws -> Int {
            let renderer = ImageRenderer(content: view.environment(\.appTypeScale, scale).frame(width: 260))
            renderer.scale = 1
            return try #require(renderer.cgImage).height
        }
        let choices = AppSegmentedRow {
            AppSegment("Left to right", selected: true) {}
            AppSegment("Right to left", selected: false) {}
        }
        let field = AppTextField("Server URL", value: .constant(""), singleLine: true)
        let button = AppButton("Connect another") {}
        let title = AppScreenTitle("Where are your books?")
        #expect(try height(choices, scale: 2) >= 2 * height(choices, scale: 1))
        #expect(try height(field, scale: 2) > height(field, scale: 1))
        #expect(try height(button, scale: 3) > height(button, scale: 1))
        #expect(try height(title, scale: 2) > height(title, scale: 1))
    }
}
