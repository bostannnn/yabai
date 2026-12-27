import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPageViewportStateTest {
  let containerSize = ReaderIntSize(width: 1000, height: 1000)
  let squareImageSize = ReaderIntSize(width: 1000, height: 1000)
  @Test("the zoom map follows a fitted landscape spread through a pan and reset")
  func zoomWindow() throws {
    let state = try viewportState()
    let spread = ReaderIntSize(width: 2000, height: 1000)
    state.zoomTo(targetScale: 2, focalPoint: containerSize.center, resetOffsetAtMinimum: false,
      containerSize: containerSize, imageSize: spread, fitMode: .FitPage)
    #expect(state.window == ReaderZoomWindow(pageAspect: 2, left: 0.25, top: 0, right: 0.75, bottom: 1))
    state.onPan(panChange: .init(x: -500, y: 0), containerSize: containerSize, imageSize: spread, fitMode: .FitPage)
    #expect(state.window == ReaderZoomWindow(pageAspect: 2, left: 0.5, top: 0, right: 1, bottom: 1))
    state.reset()
    #expect(state.window == ReaderZoomWindow(pageAspect: 2, left: 0, top: 0, right: 1, bottom: 1))
  }

  @Test("zoom keeps focal content point stationary") func test0() throws {

    let state = try viewportState()
    let focalPoint = ReaderOffset(x: 250, y: 300)
    let contentPointBefore = state.contentPointAt(focalPoint, containerSize)

    state.onGesture(
      centroid: focalPoint, zoomChange: 2, panChange: ReaderOffset.zero,
      containerSize: containerSize, imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    assertOffsetEquals(contentPointBefore, state.contentPointAt(focalPoint, containerSize))
    assertOffsetEquals(ReaderOffset(x: 250, y: 200), state.offset)

  }
  @Test("pan follows screen distance at every zoom") func test1() throws {

    let state = try viewportState()
    state.zoomTo(
      targetScale: 4, focalPoint: containerSize.center, resetOffsetAtMinimum: false,
      containerSize: containerSize, imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    let consumed = state.onPan(
      panChange: ReaderOffset(x: 120, y: -85), containerSize: containerSize,
      imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    assertOffsetEquals(ReaderOffset(x: 120, y: -85), consumed)
    assertOffsetEquals(ReaderOffset(x: 120, y: -85), state.offset)

  }
  @Test("pan clamps at bounds and reports directional handoff") func test2() throws {

    let state = try viewportState()
    state.zoomTo(
      targetScale: 2, focalPoint: containerSize.center, resetOffsetAtMinimum: false,
      containerSize: containerSize, imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)
    state.onPan(
      panChange: ReaderOffset(x: 1000, y: 0), containerSize: containerSize,
      imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    assertEquals(500, state.offset.x, 0.001)
    assertFalse(
      state.canConsumePan(
        panChange: ReaderOffset(x: 40, y: 0), containerSize: containerSize,
        imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage))
    assertTrue(
      state.canConsumePan(
        panChange: ReaderOffset(x: -40, y: 0), containerSize: containerSize,
        imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage))

  }
  @Test("pan remains consumable when either axis has room") func test3() throws {

    let state = try viewportState()
    state.zoomTo(
      targetScale: 2, focalPoint: containerSize.center, resetOffsetAtMinimum: false,
      containerSize: containerSize, imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)
    state.onPan(
      panChange: ReaderOffset(x: 1000, y: 0), containerSize: containerSize,
      imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    assertTrue(
      state.canConsumePan(
        panChange: ReaderOffset(x: 40, y: 30), containerSize: containerSize,
        imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage))

  }
  @Test("composite spread normalizes pages to their rendered height") func test4() throws {

    let composite = try equalHeightCompositeImageSize(imageSizes: [
      ReaderIntSize(width: 1000, height: 2000), ReaderIntSize(width: 1000, height: 1000),
    ])

    assertEquals(ReaderIntSize(width: 3000, height: 2000), composite)

  }
  @Test("composite spread uses the same minimum ratio as row weights") func test5() throws {

    let composite = try equalHeightCompositeImageSize(
      imageSizes: [
        ReaderIntSize(width: 400, height: 1000), ReaderIntSize(width: 600, height: 1000),
      ], minimumAspectRatio: 0.5)

    assertEquals(ReaderIntSize(width: 1100, height: 1000), composite)

  }
  @Test("layout resize preserves relative pan position") func test6() throws {

    let state = try viewportState()
    state.zoomTo(
      targetScale: 2, focalPoint: containerSize.center, resetOffsetAtMinimum: false,
      containerSize: containerSize, imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)
    state.onPan(
      panChange: ReaderOffset(x: 250, y: -125), containerSize: containerSize,
      imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    state.reconcileLayout(
      containerSize: ReaderIntSize(width: 2000, height: 2000), imageSize: squareImageSize,
      fitMode: ComicPageFitMode.FitPage)

    assertOffsetEquals(ReaderOffset(x: 500, y: -250), state.offset)

  }
  @Test("fit width can pan vertically without consuming horizontal paging") func test7() throws {

    let state = try viewportState()
    let portraitImage = ReaderIntSize(width: 1000, height: 2000)

    assertTrue(
      state.canConsumePan(
        panChange: ReaderOffset(x: 0, y: -40), containerSize: containerSize,
        imageSize: portraitImage, fitMode: ComicPageFitMode.FitWidth))
    assertFalse(
      state.canConsumePan(
        panChange: ReaderOffset(x: -40, y: 0), containerSize: containerSize,
        imageSize: portraitImage, fitMode: ComicPageFitMode.FitWidth))

  }
  @Test("reset zoom recenters the viewport") func test8() throws {

    let state = try viewportState()
    state.zoomTo(
      targetScale: 2, focalPoint: ReaderOffset(x: 200, y: 200), resetOffsetAtMinimum: false,
      containerSize: containerSize, imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    state.zoomTo(
      targetScale: 1, focalPoint: ReaderOffset(x: 200, y: 200), resetOffsetAtMinimum: true,
      containerSize: containerSize, imageSize: squareImageSize, fitMode: ComicPageFitMode.FitPage)

    assertEquals(1, state.scale, 0.001)
    assertOffsetEquals(ReaderOffset.zero, state.offset)

  }
}
