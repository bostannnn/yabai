import Testing
import YabaiUI

@testable import FeatureReaderCore

struct ReaderChromeDefaultsTest {
  @Test("strip thumbnails follow the window") func stripThumbnailsFollowTheWindow() {
    #expect(
      ReaderChromeDefaults.stripThumbnailHeight(screenWidthDp: 800, screenHeightDp: 1280) == 110)
    #expect(
      ReaderChromeDefaults.stripThumbnailHeight(screenWidthDp: 1280, screenHeightDp: 800) == 96)
    #expect(
      ReaderChromeDefaults.stripThumbnailHeight(screenWidthDp: 411, screenHeightDp: 891) == 70)
  }
  @Test("Added: portrait bars use the iPhone safe area and toast clears the measured dock")
  func portrait() {
    let geometry = readerChromeGeometry(
      window: .init(width: 393, height: 852), safeArea: .init(top: 59, bottom: 34), dockHeight: 140,
      panelOpen: false)
    #expect(geometry.topBar == .init(x: 8, y: 67, width: 377, height: 56))
    #expect(geometry.dock == .init(x: 8, y: 670, width: 377, height: 140))
    #expect(geometry.slot.sheetMaxHeight == 852 * 0.7)
    #expect(geometry.slot.topBarInset == 74)
    #expect(geometry.dockReach == 182)
    #expect(
      readerToastPlacement(barsVisible: true, dockReach: geometry.dockReach).bottomPadding == 194)
    #expect(
      !readerToastPlacement(barsVisible: true, dockReach: geometry.dockReach).aboveNavigationBar)
    #expect(
      readerToastPlacement(barsVisible: false, dockReach: geometry.dockReach).bottomPadding == 44)
  }
  @Test("Added: landscape bars clear the cutout and panels hide the dock") func landscape() {
    let geometry = readerChromeGeometry(
      window: .init(width: 852, height: 393),
      safeArea: .init(bottom: 21, leading: 59, trailing: 59), dockHeight: 60, panelOpen: true)
    #expect(geometry.topBar == .init(x: 67, y: 8, width: 718, height: 56))
    #expect(geometry.dock == .init(x: 67, y: 304, width: 718, height: 60))
    #expect(!geometry.dockVisible && geometry.dockReach == 0)
    let panel = appFloatingPanelFrame(
      container: geometry.safeFrame.size, contentHeight: 900, topBarInset: geometry.slot.topBarInset
    )
    #expect(panel.width == 360 && panel.minY == 74 && panel.maxY == 372)
    #expect(readerToastPlacement(barsVisible: true, dockReach: 0).bottomPadding == 44)
  }
  @Test("Added: the phone sheet is capped below the top bar") func sheetCap() {
    let frame = appFloatingPanelFrame(
      container: .init(width: 393, height: 759), contentHeight: 2000, topBarInset: 74,
      maxHeight: 852 * 0.7, windowHeight: 852)
    #expect(frame.height == 852 * 0.7)
    #expect(frame.minY >= 74)
  }
}
