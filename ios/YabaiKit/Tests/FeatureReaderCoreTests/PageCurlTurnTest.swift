import Testing

@testable import FeatureReaderCore

struct PageCurlTurnTest {
  @Test("forward turn starts at rest and catches the grabbed edge up with the finger")
  func forward() throws {
    let turn = sampleTurn(.Edge)
    let grab = try turn.grabPoint(touchY: 300)
    let start = ReaderOffset(x: 400, y: 300)
    let atStart = turn.edgeForFinger(grab: grab, start: start, finger: start)
    let halfway = turn.edgeForFinger(grab: grab, start: start, finger: .init(x: 350, y: 300))
    let caughtUp = turn.edgeForFinger(grab: grab, start: start, finger: .init(x: 250, y: 280))
    expectNear(atStart.x, grab.x, 0.01)
    expectNear(atStart.y, grab.y, 0.01)
    expectNear(halfway.x, 400, 0.01)
    expectNear(caughtUp.x, 250, 0.01)
    expectNear(caughtUp.y, 280, 0.01)
  }
  @Test("off centre manual grabs preserve the finger height") func offCenter() throws {
    let turn = sampleTurn(.Edge)
    let grab = try turn.grabPoint(touchY: 450)
    let start = ReaderOffset(x: 480, y: 450)
    let edge = turn.edgeForFinger(grab: grab, start: start, finger: .init(x: 200, y: 450))
    expectNear(grab.y, 450, 0.01)
    expectNear(try turn.grabPoint(touchY: 300).y, 300, 0.01)
    expectNear(edge.x, 200, 0.01)
    expectNear(edge.y, 450, 0.01)
  }
  @Test(
    "backward single page turn starts turned and brings the roll's leading edge under the finger")
  func backward() throws {
    let turn = sampleTurn(.Fold)
    let grab = try turn.grabPoint(touchY: 300)
    let start = ReaderOffset(x: 110, y: 300)
    let atStart = turn.edgeForFinger(grab: grab, start: start, finger: start)
    let dragged = turn.edgeForFinger(grab: grab, start: start, finger: .init(x: 260, y: 300))
    let axis = calculatePageCurlAxis(sheet: turn.sheet, grab: grab, edge: dragged)
    expectNear(atStart.x, turn.sheet.turnedPoint(grab: grab).x, 0.01)
    expectNear(axis.originX + axis.directionX * axis.radius, 260, 0.5)
  }
  @Test("backward turn dragged past the page lays the previous page flat instead of overshooting")
  func pastPage() throws {
    let turn = sampleTurn(.Fold)
    let grab = try turn.grabPoint(touchY: 300)
    let edge = turn.edgeForFinger(
      grab: grab, start: .init(x: 300, y: 300), finger: .init(x: 700, y: 300))
    expectNear(edge.x, grab.x, 0.01)
    expectNear(edge.y, grab.y, 0.01)
    expectNear(turn.commitProgress(grab: grab, edge: edge), 1, 0.0001)
  }
  @Test("commit progress and velocity point toward the target page") func direction() throws {
    let forward = sampleTurn(.Edge)
    let backward = sampleTurn(.Fold)
    let grab = try forward.grabPoint(touchY: 300)
    expectNear(forward.commitProgress(grab: grab, edge: forward.restingEdge(grab: grab)), 0, 0.0001)
    expectNear(
      forward.commitProgress(grab: grab, edge: forward.committedEdge(grab: grab)), 1, 0.0001)
    expectNear(
      backward.commitProgress(grab: grab, edge: backward.restingEdge(grab: grab)), 0, 0.0001)
    expectNear(
      backward.commitProgress(grab: grab, edge: backward.committedEdge(grab: grab)), 1, 0.0001)
    #expect(forward.commitVelocity(horizontalVelocity: -800) > 0)
    #expect(backward.commitVelocity(horizontalVelocity: 800) > 0)
  }
  @Test("automatic turn runs from rest to the target page") func automatic() throws {
    for follow: PageCurlFollow in [.Edge, .Fold] {
      let turn = sampleTurn(follow)
      let grab = try turn.grabPoint(touchY: 500)
      let start = turn.automaticTurnEdge(grab: grab, fraction: 0)
      let end = turn.automaticTurnEdge(grab: grab, fraction: 1)
      expectNear(start.x, turn.restingEdge(grab: grab).x, 0.01)
      expectNear(end.x, turn.committedEdge(grab: grab).x, 0.01)
      expectNear(end.y, grab.y, 0.01)
    }
  }
  @Test("settling takes longer the further the page has to travel") func settling() throws {
    let turn = sampleTurn(.Edge)
    let grab = try turn.grabPoint(touchY: 300)
    let short = turn.settleDurationMillis(from: .init(x: grab.x - 40, y: grab.y), to: grab)
    let long = turn.settleDurationMillis(from: grab, to: turn.committedEdge(grab: grab))
    #expect(short < long)
  }
  @Test func builderEmptyAndRightHinge() throws {
    let paper = ReaderIntRect(left: 100, top: 0, right: 500, bottom: 600)
    let empty = ReaderIntRect(left: 0, top: 0, right: 0, bottom: 100)
    #expect(
      buildPageCurlTurn(
        target: .Next, paperBounds: empty, bookBounds: paper, outward: 1, follow: .Edge,
        backIsFacingPage: false) == nil)
    #expect(
      buildPageCurlTurn(
        target: .Next, paperBounds: paper, bookBounds: empty, outward: 1, follow: .Edge,
        backIsFacingPage: false) == nil)
    let turn = try #require(
      buildPageCurlTurn(
        target: .Previous, paperBounds: paper, bookBounds: paper, outward: -1, follow: .Fold,
        backIsFacingPage: true))
    #expect(turn.sheet.hingeX == 500)
    #expect(turn.sheetIsAdjacentPage)
    #expect(turn.backIsFacingPage)
  }
}
private func sampleTurn(_ follow: PageCurlFollow) -> PageCurlTurn {
  let paper = ReaderIntRect(left: 100, top: 0, right: 500, bottom: 600)
  return .init(
    target: follow == .Edge ? .Next : .Previous,
    sheet: .init(hingeX: 100, top: 0, bottom: 600, width: 400, outward: 1),
    paperBounds: paper, bookBounds: paper, follow: follow, backIsFacingPage: false)
}
