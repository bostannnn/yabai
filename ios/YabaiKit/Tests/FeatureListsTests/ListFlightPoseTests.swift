import SwiftUI
import Testing
@testable import FeatureLists

@MainActor struct ListFlightPoseTests {
  typealias Pose = ListFlightPose
  let folder = CGRect(x: 20, y: 600, width: 360, height: 196)
  let screen = CGRect(x: 0, y: 0, width: 400, height: 900)
  let covers = (0..<3).map { index in
    ListFlightCover(item: listBook("book\(index)"), index: index,
      from: CGRect(x: 200 + index * 24, y: 620, width: 76, height: 114),
      to: CGRect(x: 20 + index * 125, y: 420, width: 115, height: 172))
  }

  @Test func everythingStartsInTheFolderAndEndsOnThePage() {
    for cover in covers {
      #expect(Pose.cover(cover, 0) == cover.from)
      #expect(Pose.cover(cover, 0.01) == cover.from)
      for p: CGFloat in [0.99, 1] {
        let landed = Pose.cover(cover, p)
        #expect(abs(landed.minX - cover.to.minX) < 0.01)
        #expect(abs(landed.minY - cover.to.minY) < 0.01)
        #expect(landed.size == cover.to.size)
        #expect(Pose.shade(cover.index, p, 0.28) == 0)
      }
    }
    #expect(Pose.between(folder, screen, 0) == folder)
    #expect(Pose.between(folder, screen, 1) == screen)
    #expect(Pose.sheetBelow(0) == 1 && Pose.sheetBelow(1) == 0)
    #expect(Pose.name(1) == 1 && Pose.rest(1) == 1)
  }

  @Test func theCoversLeaveOneAfterAnotherAndWhatTheFolderLacksComesLast() {
    let way = covers.map { (Pose.cover($0, 0.3, arc: 0).minY - $0.from.minY) / ($0.to.minY - $0.from.minY) }
    #expect(way[0] > way[1] && way[1] > way[2])
    #expect(Pose.rest(0.4) == 0)
    #expect(Pose.cover(covers[0], 0.45).minY < Pose.cover(covers[0], 0.45, arc: 0).minY)
  }

  @Test func kotlinIntermediateValuesAndPhoneCorners() {
    let expected: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
      (139.67388, 526.90526, 89.07066, 0),
      (203.93037, 552.00590, 85.90779, 0.104434),
      (251.96066, 574.34765, 83.02117, 0.229592)
    ]
    for (cover, reference) in zip(covers, expected) {
      let rect = Pose.cover(cover, 0.35)
      #expect(abs(rect.minX - reference.0) < 0.001)
      #expect(abs(rect.minY - reference.1) < 0.001)
      #expect(abs(rect.width - reference.2) < 0.001)
      #expect(abs(Pose.shade(cover.index, 0.35, CGFloat(cover.index) * 0.14) - reference.3) < 0.00001)
    }
    #expect(abs(Pose.name(0.6) - 0.791370) < 0.00001)
    #expect(abs(Pose.sheetBelow(0.6) - 0.432006) < 0.00001)
    #expect(abs(Pose.rest(0.6) - 0.042969) < 0.00001)
    #expect([0, 0.25, 0.5, 0.85, 1].map(Pose.corner) == [26, 36, 46, 46, 46])
    for step in 0...100 {
      let p = CGFloat(step) / 100
      let path = FlightPart.Window(folder: folder, progress: p, flyers: true).path(in: screen)
      #expect(abs(path.boundingRect.maxY - Pose.between(folder, screen, p).maxY) < 0.001)
    }
  }

  @Test func theNameStaysInItsWindow() {
    for (top, wanted) in [(CGFloat(430), CGFloat(452)), (760, 782)] {
      var last = CGFloat.infinity
      for step in 0...100 {
        let p = CGFloat(step) / 100
        let window = top * (1 - p)
        let y = Pose.nameTop(wanted + (122 - wanted) * Pose.name(p), windowTop: window, p)
        #expect(y >= window + 10 - 0.001 && y <= last)
        last = y
      }
      #expect(abs(Pose.nameTop(wanted, windowTop: top, 0) - wanted) < 0.001)
      #expect(abs(last - 122) < 0.001)
    }
  }

  @Test func theColourFillsTheWindowUntilItReachesTheClock() {
    let folder = CGRect(x: 40, y: 300, width: 300, height: 200), page = CGRect(x: 0, y: 0, width: 1000, height: 800)
    #expect(Pose.field(from: folder, to: page, clock: 24, 0) == folder)
    #expect(Pose.field(from: folder, to: page, clock: 24, 0.5) == Pose.between(folder, page, 0.5))
    #expect(Pose.field(from: folder, to: page, clock: 24, 1) == CGRect(x: 0, y: 24, width: 1000, height: 776))
    #expect(Pose.field(from: nil, to: page, clock: 0, 0.3) == page)
    for step in 0...20 {
      let share = CGFloat(step) / 20
      #expect(abs(Pose.field(from: folder, to: page, clock: 24, share).maxY - Pose.between(folder, page, share).maxY) < 0.001)
    }
  }
}
