import Foundation
import Testing
@testable import YabaiUI

struct AppFloatingPanelLayoutTest {
    @Test("every placement is a full-width bottom sheet in a compact window") func everyPlacementIsAFullWidthBottomSheetInACompactWindow() {
        for placement in AppFloatingPanelPlacement.allCases {
            let layout = resolveAppFloatingPanelLayout(placement: placement, windowWidth: .compact, width: 400)
            #expect(layout.mode == .bottomSheet); #expect(layout.alignment == .bottomCenter); #expect(layout.width == nil); #expect(!layout.fillHeight)
        }
    }
    @Test("medium and expanded windows get edge panels") func mediumAndExpandedWindowsGetEdgePanels() {
        for windowWidth in [AppFloatingPanelWindowWidth.medium, .expanded] {
            #expect(resolveAppFloatingPanelLayout(placement: .end, windowWidth: windowWidth, width: 400).mode == .edgePanel)
        }
    }
    @Test("start and end placements are full-height edge panels at the requested width") func startAndEndPlacementsAreFullHeightEdgePanelsAtTheRequestedWidth() {
        let start = resolveAppFloatingPanelLayout(placement: .start, windowWidth: .medium, width: 360)
        let end = resolveAppFloatingPanelLayout(placement: .end, windowWidth: .medium, width: 400)
        #expect(start.mode == .edgePanel); #expect(start.alignment == .centerStart); #expect(start.width == 360); #expect(start.fillHeight)
        #expect(end.mode == .edgePanel); #expect(end.alignment == .centerEnd); #expect(end.width == 400); #expect(end.fillHeight)
    }
    @Test("top-end placement is a content-sized card under the bar") func topEndPlacementIsAContentSizedCardUnderTheBar() {
        let layout = resolveAppFloatingPanelLayout(placement: .topEnd, windowWidth: .medium, width: 400)
        #expect(layout.mode == .anchoredCard); #expect(layout.alignment == .topEnd); #expect(layout.width == 400); #expect(!layout.fillHeight)
    }
    @Test("default widths match the side sheet for end placements and the contents panel for start") func defaultWidthsMatchTheSideSheetForEndPlacementsAndTheContentsPanelForStart() {
        #expect(AppFloatingPanelDefaults.width(.start) == 360)
        #expect(AppFloatingPanelDefaults.width(.end) == AppLayout.sheetWidth)
        #expect(AppFloatingPanelDefaults.width(.topEnd) == AppLayout.sheetWidth)
    }
    @Test func phoneOrientationAndFrames() {
        #expect(resolveAppFloatingPanelLayout(container: CGSize(width: 393, height: 852)).mode == .bottomSheet)
        #expect(resolveAppFloatingPanelLayout(container: CGSize(width: 852, height: 393)).mode == .edgePanel)
        #expect(resolveAppFloatingPanelLayout(container: CGSize(width: 500, height: 300)).width == 360)
        #expect(resolveAppFloatingPanelLayout(container: CGSize(width: 600, height: 600)).mode == .bottomSheet)
        let portrait = appFloatingPanelFrame(container: CGSize(width: 393, height: 852), contentHeight: 1000)
        #expect(abs(portrait.height - 596.4) < 0.001); #expect(abs(portrait.minY - 255.6) < 0.001); #expect(portrait.width == 393)
        #expect(appFloatingPanelFrame(container: CGSize(width: 393, height: 852), contentHeight: 200).minY == 652)
        #expect(appFloatingPanelFrame(container: CGSize(width: 852, height: 393), contentHeight: 1000, topBarInset: 64) == CGRect(x: 492, y: 64, width: 360, height: 329))
    }
}
