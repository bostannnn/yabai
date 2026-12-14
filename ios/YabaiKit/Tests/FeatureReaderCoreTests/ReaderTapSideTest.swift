import Testing

@testable import FeatureReaderCore

struct ReaderTapSideTest {
  @Test("a phone keeps a quarter of the width on each side") func phone() {
    let width: Float = 411 * 2.625
    let maxZone: Float = 160 * 2.625
    expectNear(readerTapZoneWidth(width: width, maxZoneWidth: maxZone), width * 0.25, 0.01)
    #expect(readerTapSide(tapX: width * 0.24, width: width, maxZoneWidth: maxZone) == .Left)
    #expect(readerTapSide(tapX: width * 0.5, width: width, maxZoneWidth: maxZone) == .Middle)
    #expect(readerTapSide(tapX: width * 0.76, width: width, maxZoneWidth: maxZone) == .Right)
  }
  @Test("a tablet spread turns only within an inch of each edge") func tablet() {
    let density: Float = 2.625
    let width: Float = 1292 * 2.625
    let maxZone: Float = 160 * 2.625
    expectNear(readerTapZoneWidth(width: width, maxZoneWidth: maxZone), maxZone, 0.01)
    #expect(readerTapSide(tapX: 150 * density, width: width, maxZoneWidth: maxZone) == .Left)
    #expect(readerTapSide(tapX: 323 * density, width: width, maxZoneWidth: maxZone) == .Middle)
    #expect(readerTapSide(tapX: 969 * density, width: width, maxZoneWidth: maxZone) == .Middle)
    #expect(readerTapSide(tapX: 1142 * density, width: width, maxZoneWidth: maxZone) == .Right)
  }
  @Test("an unmeasured page has only a middle") func unmeasured() {
    #expect(readerTapSide(tapX: 5, width: 0, maxZoneWidth: 100) == .Middle)
  }
  @Test func pointOverloadAndBoundaries() {
    #expect(readerTapSide(tapX: 160, width: 1292) == .Left)
    #expect(readerTapSide(tapX: 161, width: 1292) == .Middle)
    #expect(readerTapSide(tapX: 1132, width: 1292) == .Right)
  }
}
