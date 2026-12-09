import CoreModel
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryCoverPaletteTest {
  @Test("the two biggest colours are the ambient pair and a vivid one is the accent") func test0()
    throws
  {
    let swatches = try #require(
      coverSwatches(cover((0xFF2B_2F4E, 3000), (0xFF5D_3C50, 2000), (0xFFE0_7A62, 400))))
    assertNear(0xFF2B_2F4E, swatches.ambient)
    assertNear(0xFF5D_3C50, swatches.ambientSecond)
    assertNear(0xFFE0_7A62, try #require(swatches.accent))
  }
  @Test("near shades fold into one colour") func test1() throws {
    let swatches = try #require(
      coverSwatches(cover((0xFF2B_2F4E, 2000), (0xFF2F_3352, 2000), (0xFFD9_C9A0, 1000))))
    assertNear(0xFFD9_C9A0, swatches.ambientSecond, tolerance: 4)
  }
  @Test("a grey cover has no accent") func test2() throws {
    let swatches = try #require(
      coverSwatches(cover((0xFFF2_F2F2, 3000), (0xFF20_2020, 2000), (0xFF80_8080, 400))))
    #expect(swatches.accent == nil)
  }
  @Test("too dark or too light colours do not become the accent") func test3() throws {
    let swatches = try #require(
      coverSwatches(cover((0xFF10_1010, 3000), (0xFF30_0808, 2000), (0xFF3A_8F2C, 300))))
    let accent = try #require(swatches.accent)
    #expect((Float(100)...Float(120)).contains(Hsl.of(accent).h))
  }
  @Test("transparent pixels are ignored and an empty cover has no swatches") func test4() throws {
    #expect(coverSwatches(Array(repeating: 0x00FF_0000, count: 100)) == nil)
    let swatches = try #require(
      coverSwatches(Array(repeating: 0x00FF_0000, count: 100) + cover((0xFF2B_2F4E, 10))))
    assertNear(0xFF2B_2F4E, swatches.ambient)
  }
  private func cover(_ colors: (UInt32, Int)...) -> [Int32] {
    colors.flatMap { argb, count in Array(repeating: Int32(bitPattern: argb), count: count) }
  }
  private func assertNear(
    _ expected: UInt32, _ actual: Int32, tolerance: Int = 2,
    sourceLocation: SourceLocation = #_sourceLocation
  ) {
    for shift in [16, 8, 0] {
      let delta = Int((expected >> shift) & 255) - Int((actual >> shift) & 255)
      #expect(abs(delta) <= tolerance, sourceLocation: sourceLocation)
    }
    #expect(UInt32(bitPattern: actual) >> 24 == 255, sourceLocation: sourceLocation)
  }
}
