import Foundation
import Testing

@testable import FeatureReaderCore

struct PageCurlMathTest {
  @Test("shader surface is gated to a Metal device and compiled library") @MainActor
  func shaderGate() {
    switch PageCurlMetalRenderer.shared {
    case .success: #expect(isPageCurlShaderSupported())
    case .failure: #expect(!isPageCurlShaderSupported())
    }
    #expect(throws: PageCurlMetalError.self) { try PageCurlMetalRenderer(device: nil) }
  }
  @Test("curl commit threshold commits past threshold and cancels at or below it") func threshold()
  {
    #expect(!shouldCommitPageCurl(progress: 0.25))
    #expect(shouldCommitPageCurl(progress: 0.251))
    #expect(shouldCommitPageCurl(progress: 0.1, velocity: 1.6))
    #expect(!shouldCommitPageCurl(progress: 0.1, velocity: -1.6))
    #expect(!shouldCommitPageCurl(progress: 0.4, velocity: -1.6))
  }
  @Test("drags past the slop pick the target in reading order") func readingOrder() {
    #expect(resolvePageCurlTarget(horizontalDrag: -9, rightToLeft: false, touchSlop: 8) == .Next)
    #expect(resolvePageCurlTarget(horizontalDrag: 9, rightToLeft: false, touchSlop: 8) == .Previous)
    #expect(resolvePageCurlTarget(horizontalDrag: 9, rightToLeft: true, touchSlop: 8) == .Next)
  }
  @Test("short drags do not pick a curl target") func short() {
    #expect(resolvePageCurlTarget(horizontalDrag: 8, rightToLeft: false, touchSlop: 8) == nil)
  }
  @Test("edge resting at the grab point leaves the whole page flat") func flat() throws {
    let sheet = ltrSheet()
    let grab = try sheet.grabPoint(y: 300)
    let axis = calculatePageCurlAxis(sheet: sheet, grab: grab, edge: grab)
    for corner in sheet.corners { #expect(axis.coordinateOf(corner) <= 0) }
  }
  @Test("grabbed paper point is drawn under the edge on and off the roll") func underEdge() throws {
    let sheet = ltrSheet()
    let grab = try sheet.grabPoint(y: 300)
    for edge in [
      ReaderOffset(x: grab.x - 240, y: grab.y), .init(x: grab.x - 310, y: grab.y - 70),
      .init(x: grab.x - 12, y: grab.y),
    ] {
      let axis = calculatePageCurlAxis(sheet: sheet, grab: grab, edge: edge)
      let drawn = axis.screenPositionOf(grab)
      expectNear(drawn.x, edge.x, 0.5)
      expectNear(drawn.y, edge.y, 0.5)
    }
  }
  @Test("turned edge folds flat at the spine") func turned() throws {
    let sheet = ltrSheet()
    let grab = try sheet.grabPoint(y: 300)
    let axis = calculatePageCurlAxis(sheet: sheet, grab: grab, edge: sheet.turnedPoint(grab: grab))
    expectNear(axis.radius, 0, 0.001)
    expectNear(axis.directionX, 1, 0.0001)
    expectNear(axis.coordinateOf(.init(x: sheet.hingeX, y: sheet.top)), 0, 0.01)
    expectNear(axis.coordinateOf(.init(x: sheet.hingeX, y: sheet.bottom)), 0, 0.01)
  }
  @Test("clamped edge never lifts the spine") func spine() throws {
    let sheet = ltrSheet()
    let grab = try sheet.grabPoint(y: 520)
    for finger in [ReaderOffset(x: -900, y: 520), .init(x: -300, y: -400), .init(x: 50, y: 1500)] {
      let edge = clampPageCurlEdge(sheet: sheet, grab: grab, edge: finger)
      let axis = calculatePageCurlAxis(sheet: sheet, grab: grab, edge: edge)
      #expect(axis.coordinateOf(.init(x: sheet.hingeX, y: sheet.top)) <= 0.5)
      #expect(axis.coordinateOf(.init(x: sheet.hingeX, y: sheet.bottom)) <= 0.5)
    }
  }
  @Test("rtl sheet is hinged on the right and curls toward the left") func rtl() throws {
    let sheet = PageCurlSheet(hingeX: 500, top: 0, bottom: 600, width: 400, outward: -1)
    let grab = try sheet.grabPoint(y: 300)
    let axis = calculatePageCurlAxis(
      sheet: sheet, grab: grab, edge: .init(x: grab.x + 150, y: grab.y))
    expectNear(grab.x, 100, 0.0001)
    expectNear(axis.directionX, -1, 0.0001)
    expectNear(sheet.turnedPoint(grab: grab).x, 900, 0.0001)
  }
  @Test("roll arc solver inverts the roll projection") func rollArc() {
    let radius: Float = 40
    for distance: Float in [0, 1, 20, 70, 125] {
      let arc = solvePageCurlRollArc(distance: distance, radius: radius)
      expectNear(arc - radius * sin(arc / radius), distance, 0.01)
    }
  }
  @Test func invalidBoundsThrowAndZeroRadiusDoesNotTrap() {
    #expect(throws: ReaderGeometryError.self) {
      try PageCurlSheet(hingeX: 0, top: 100, bottom: 0, width: 100, outward: 1).grabPoint(y: 50)
    }
    #expect(solvePageCurlRollArc(distance: 10, radius: 0) == 0)
  }
}
private func ltrSheet() -> PageCurlSheet {
  .init(hingeX: 100, top: 0, bottom: 600, width: 400, outward: 1)
}
extension PageCurlSheet {
  fileprivate var corners: [ReaderOffset] {
    [
      .init(x: hingeX, y: top), .init(x: hingeX, y: bottom),
      .init(x: hingeX + outward * width, y: top), .init(x: hingeX + outward * width, y: bottom),
    ]
  }
}
extension PageCurlAxis {
  fileprivate func coordinateOf(_ point: ReaderOffset) -> Float {
    (point.x - originX) * directionX + (point.y - originY) * directionY
  }
  fileprivate func screenPositionOf(_ paper: ReaderOffset) -> ReaderOffset {
    let arc = coordinateOf(paper)
    let screen = arc >= Float.pi * radius ? Float.pi * radius - arc : radius * sin(arc / radius)
    let shift = screen - arc
    return .init(x: paper.x + directionX * shift, y: paper.y + directionY * shift)
  }
}
