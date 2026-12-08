import Testing

@testable import FeatureReaderCore

struct ReaderPageNumbersTest {
  @Test("a number is centred at its fraction of the width") func centered() throws {
    #expect(
      try readerPageNumberLeft(centerFraction: 0.5, containerWidth: 1000, labelWidth: 100) == 450)
    #expect(
      try readerPageNumberLeft(centerFraction: 0.25, containerWidth: 1000, labelWidth: 100) == 200)
    #expect(
      try readerPageNumberLeft(centerFraction: 0.75, containerWidth: 1000, labelWidth: 100) == 700)
  }
  @Test("a number near an edge stays on screen") func edge() throws {
    #expect(
      try readerPageNumberLeft(centerFraction: 0.01, containerWidth: 1000, labelWidth: 100) == 0)
    #expect(
      try readerPageNumberLeft(centerFraction: 0.99, containerWidth: 1000, labelWidth: 100) == 900)
  }
  @Test("a label wider than the container starts at its left edge") func wider() throws {
    #expect(try readerPageNumberLeft(centerFraction: 0.5, containerWidth: 80, labelWidth: 100) == 0)
  }
  @Test func kotlinRoundingAndNaN() throws {
    #expect(try readerPageNumberLeft(centerFraction: 0.5, containerWidth: 100, labelWidth: 1) == 50)
    #expect(throws: ReaderGeometryError.self) {
      try readerPageNumberLeft(centerFraction: .nan, containerWidth: 100, labelWidth: 1)
    }
  }
}
