import Foundation
import Testing
@testable import FeatureLibrary

struct LibraryFoldMetricsTest {
  private let phone = libraryFoldMetrics(width: 390, height: 844, statusBar: 47, fontScale: 1)

  private func near(_ expected: CGFloat, _ actual: CGFloat, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(abs(expected - actual) <= 0.6, sourceLocation: sourceLocation)
  }

  @Test("the prototype's phone gets the prototype's header")
  func phoneHeader() {
    near(480, 47 + phone.height)
    near(160, phone.cover.width)
    near(240, phone.cover.height)
    near(374, phone.range)
    near(367, 47 + phone.wordsTop)
    #expect(!phone.stacked)
    #expect(!phone.startsUp)
  }

  @Test("the front cover starts in the middle and ends as the bar's small one")
  func frontCover() {
    let open = phone.coverAt(0)
    near(195, open.centerX)
    near(phone.coverCenterY, open.centerY)
    #expect(open.scale == 1)
    let bar = phone.coverAt(1)
    near(37, bar.centerX)
    near(27.5, bar.centerY)
    near(34, phone.cover.width * CGFloat(bar.scale))
    let early = phone.coverAt(0.1)
    #expect(early.scale < 1)
    near(195 - (phone.cover.width - phone.cover.width * CGFloat(early.scale)) / 2, early.centerX)
  }

  @Test("the header never leaves the window without a list")
  func windows() {
    for scale: Float in [0.85, 1, 1.15, 1.3, 1.6, 2] {
      for width in stride(from: 320, through: 900, by: 20) {
        for height in stride(from: 360, through: 1400, by: 20) {
          let header = libraryFoldMetrics(
            width: CGFloat(width), height: CGFloat(height), statusBar: 24, fontScale: scale)
          #expect(header.cover.height > 0)
          if !header.compactWords { #expect(header.cover.height >= 96) }
          #expect(header.height + 24 <= CGFloat(height))
          #expect(header.range > 0)
          if height >= 640 && scale <= 1.3 {
            #expect(header.height + 24 <= CGFloat(height) * 0.7)
          }
          #expect(header.startsUp == (height < 480))
          #expect(header.wordsTop + 60 <= header.height)
        }
      }
    }
  }

  @Test("large text takes room from the cover and stacks the numbers")
  func largeText() {
    let sizes = [Float(1), 1.3, 1.6, 2].map {
      libraryFoldMetrics(width: 390, height: 844, statusBar: 47, fontScale: $0)
    }
    #expect(sizes[0].cover == sizes[1].cover)
    for (small, large) in zip(sizes.dropFirst(), sizes.dropFirst(2)) {
      #expect(large.cover.height < small.cover.height)
    }
    for (small, large) in zip(sizes, sizes.dropFirst()) { #expect(large.height >= small.height) }
    #expect(sizes.map(\.stacked) == [false, false, true, true])
    #expect(libraryFoldMetrics(width: 320, height: 640, statusBar: 24, fontScale: 1.3).stacked)
  }

  @Test("an upright tablet has the large cover, and a phone on its side starts with the list")
  func tabletAndPhone() {
    let tablet = libraryFoldMetrics(width: 800, height: 1280, statusBar: 24, fontScale: 1)
    near(200, tablet.cover.width)
    near(300, tablet.cover.height)
    #expect(libraryFoldMetrics(width: 936, height: 432, statusBar: 24, fontScale: 1).startsUp)
  }

  @Test("with nothing in progress the header is short")
  func shortHeader() {
    let short = libraryFoldMetrics(width: 390, height: 844, statusBar: 47, fontScale: 1, content: .line)
    near(240, 47 + short.height)
    #expect(short.cover == .zero)
  }

  @Test("a scroll that ends between goes on or back")
  func goals() {
    func goal(_ scrolled: CGFloat, _ speed: CGFloat) -> CGFloat {
      libraryFoldGoal(scrolled: scrolled, range: 1000, velocity: speed, flick: 300)
    }
    #expect([CGFloat(1), 420, 421, 999].map { goal($0, 0) } == [0, 0, 1000, 1000])
    #expect(goal(20, 301) == 1000)
    #expect(goal(980, -301) == 0)
    #expect(libraryFoldEndsBetween(scrolled: 500, target: 900, range: 1000))
    #expect(!libraryFoldEndsBetween(scrolled: 500, target: 1200, range: 1000))
    #expect(!libraryFoldEndsBetween(scrolled: 500, target: -10, range: 1000))
    #expect(!libraryFoldEndsBetween(scrolled: 1000, target: 900, range: 1000))
    #expect(!libraryFoldEndsBetween(scrolled: 0, target: 900, range: 1000))
  }

  @Test("a touch finds the cover it lands on")
  func touches() {
    func at(_ aside: CGFloat, _ down: CGFloat) -> Int? {
      phone.booksAside(aside: phone.cover.width * aside, down: down)
    }
    let middle = LibraryFoldMetrics.coverTop + phone.cover.height / 2
    let offsets: [CGFloat] = [-1.1, -0.8, -0.49, 0, 0.49, 0.8, 1.1]
    #expect(offsets.map { at($0, middle) } == [-2, -1, 0, 0, 0, 1, 2])
    #expect(at(1.2, middle) == nil)
    #expect(at(0, LibraryFoldMetrics.coverTop - 1) == nil)
    #expect(at(1, LibraryFoldMetrics.coverTop + phone.cover.height + 20) == 0)
  }

  @Test func onlyWideLandscapePanesKeepTheListBesideTheBooks() {
    #expect(libraryListSlidesUp(size: CGSize(width: 390, height: 844), fontScale: 1))
    #expect(libraryListSlidesUp(size: CGSize(width: 900, height: 479), fontScale: 1))
    #expect(!libraryListSlidesUp(size: CGSize(width: 900, height: 600), fontScale: 1))
    #expect(libraryListSlidesUp(size: CGSize(width: 900, height: 600), fontScale: 1.6))
    #expect(!libraryListSlidesUp(size: CGSize(width: 1200, height: 900), fontScale: 1.6))
  }

  @Test func shortWindowFitsTitleProgressAndThreeFacts() {
    for width: CGFloat in [320, 740] {
      let header = libraryFoldMetrics(width: width, height: 360, statusBar: 24, fontScale: 2)
      #expect(header.compactWords)
      let facts: CGFloat = header.stacked ? 102 : 34
      #expect(header.wordsTop + header.titleLine + 12 + 5 + 7 + facts <= header.height)
      #expect(header.height <= 336)
    }
  }

  private struct Fixture: Decodable {
    let windows: [Window]
    let goals: [[CGFloat]]
    struct Window: Decodable {
      let width, height, statusBar: CGFloat
      let fontScale: Float
      let content: String
      let header, coverWidth, coverHeight, titleLine, range, wordsTop: CGFloat
      let stacked, startsUp, compact: Bool
      let covers: [[CGFloat]]
      let touches: [[CGFloat?]]
    }
  }

  @Test func kotlinFixture() throws {
    let url = try #require(Bundle.module.url(
      forResource: "LibraryFold", withExtension: "json", subdirectory: "Fixtures"))
    let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    #expect(fixture.windows.count == 308)
    #expect(fixture.goals.count == 25)
    var lengthError: CGFloat = 0
    var scaleError: CGFloat = 0
    func compare(_ actual: CGFloat, _ expected: CGFloat) {
      lengthError = max(lengthError, abs(actual - expected))
      #expect(abs(actual - expected) <= 0.01)
    }
    for w in fixture.windows {
      let content = try #require(LibraryFoldContent(rawValue: w.content))
      let header = libraryFoldMetrics(
        width: w.width, height: w.height, statusBar: w.statusBar, fontScale: w.fontScale, content: content)
      compare(header.width, w.width)
      compare(header.height, w.header)
      compare(header.cover.width, w.coverWidth)
      compare(header.cover.height, w.coverHeight)
      compare(header.range, w.range)
      compare(header.wordsTop, w.wordsTop)
      compare(header.titleLine, w.titleLine)
      #expect(header.stacked == w.stacked)
      #expect(header.compactWords == w.compact)
      #expect(header.startsUp == w.startsUp)
      #expect(w.covers.count == (content == .books ? 11 : 0))
      #expect(w.touches.count == (content == .books ? 32 : 0))
      for (step, row) in w.covers.enumerated() {
        try #require(row.count == 3)
        let at = header.coverAt(Float(step) / 10)
        compare(at.centerX, row[0])
        compare(at.centerY, row[1])
        let error = abs(CGFloat(at.scale) - row[2])
        scaleError = max(scaleError, error)
        #expect(error <= 0.000001)
      }
      for row in w.touches {
        try #require(row.count == 3)
        let aside = try #require(row[0])
        let down = try #require(row[1])
        let hit = header.booksAside(aside: aside, down: down)
        #expect(hit.map { CGFloat($0) } == row[2])
      }
    }
    for row in fixture.goals {
      try #require(row.count == 5)
      let goal = libraryFoldGoal(scrolled: row[0], range: row[1], velocity: row[2], flick: row[3])
      #expect(goal == row[4])
    }
    print("LibraryFold.json maximum errors \(lengthError) pt, \(scaleError) scale")
  }
}
