import Foundation
import ImageIO
import Testing

@testable import FeatureLibraryCovers

struct LibraryCoverThumbnailGeneratorTest {
  private func generate(
    _ width: Int, _ height: Int, _ variant: LibraryCoverVariant, expectedWidth: Int,
    expectedHeight: Int
  ) async throws {
    let files = CoverTestFiles()
    let generator = LibraryCoverThumbnailGenerator()
    let source = files.cache.appendingPathComponent("source.png")
    let destination = files.cache.appendingPathComponent("destination.jpg")
    try files.image(source, width: width, height: height, blue: false)
    let result = try await generator.ensureThumbnail(
      sourceFile: source, destinationFile: destination, variant: variant)
    #expect(result == destination)
    let decoded = try coverImage(destination)
    #expect(decoded.width == expectedWidth)
    #expect(decoded.height == expectedHeight)
  }
  @Test("ensureThumbnail scales a 2 by 3 cover to the variant") func scales() async throws {
    try await generate(1000, 1500, .Grid, expectedWidth: 480, expectedHeight: 720)
  }
  @Test("ensureThumbnail keeps a wider cover's proportions instead of cropping it") func wider()
    async throws
  {
    try await generate(1200, 1500, .GridLarge, expectedWidth: 720, expectedHeight: 900)
  }
  @Test("ensureThumbnail keeps a taller cover's proportions instead of cropping it") func taller()
    async throws
  {
    try await generate(1600, 3200, .GridExtraLarge, expectedWidth: 720, expectedHeight: 1440)
  }
  @Test("ensureThumbnail keeps a smaller cover as it is") func smaller() async throws {
    try await generate(250, 350, .GridLarge, expectedWidth: 250, expectedHeight: 350)
  }
  @Test("Added: small source keeps its size and sampled large source fits its proportions")
  func addedSizes() async throws {
    try await generate(21, 17, .Shelf, expectedWidth: 21, expectedHeight: 17)
    let files = CoverTestFiles()
    let generator = LibraryCoverThumbnailGenerator()
    let source = files.cache.appendingPathComponent("large.png")
    let destination = files.files.appendingPathComponent("out.jpg")
    try files.image(source, width: 4001, height: 3001)
    _ = try await generator.ensureThumbnail(
      sourceFile: source, destinationFile: destination, variant: .Grid)
    let image = try coverImage(destination)
    #expect(image.width <= 480 && image.height <= 720)
    #expect(abs(image.width - 480) <= 1 && abs(image.height - 360) <= 1)
    #expect(
      generator.calculateInSampleSize(
        sourceWidth: 4001, sourceHeight: 3001, targetWidth: 480, targetHeight: 720) == 4)
    try expectBluePixel(image)
  }
  @Test("Added: EXIF orientation 6 uses stored dimensions") func addedOrientation() async throws {
    let files = CoverTestFiles()
    let source = files.cache.appendingPathComponent("rotated.jpg")
    let destination = files.files.appendingPathComponent("out.jpg")
    try files.image(source, width: 120, height: 80, jpeg: true, orientation: 6)
    let input = try #require(CGImageSourceCreateWithURL(source as CFURL, nil))
    let properties = try #require(
      CGImageSourceCopyPropertiesAtIndex(input, 0, nil) as? [CFString: Any])
    #expect((properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue == 6)
    _ = try await LibraryCoverThumbnailGenerator().ensureThumbnail(
      sourceFile: source, destinationFile: destination, variant: .Grid)
    let image = try coverImage(destination)
    #expect(image.width == 120 && image.height == 80)
  }
  @Test("Added: garbage and empty input produce no file") func addedInvalid() async throws {
    let files = CoverTestFiles()
    for (index, bytes) in [Data(), Data("garbage".utf8)].enumerated() {
      let source = files.cache.appendingPathComponent("source\(index)")
      let output = files.files.appendingPathComponent("out\(index)")
      try files.write(source, bytes)
      #expect(
        try await LibraryCoverThumbnailGenerator().ensureThumbnail(
          sourceFile: source, destinationFile: output, variant: .Grid) == nil)
      #expect(!FileManager.default.fileExists(atPath: output.path))
    }
  }
  @Test("Added: nonempty destination remains untouched") func addedExisting() async throws {
    let files = CoverTestFiles()
    let source = files.cache.appendingPathComponent("source.png")
    let output = files.files.appendingPathComponent("out.jpg")
    try files.image(source)
    let bytes = Data([9, 8, 7])
    try files.write(output, bytes)
    let before =
      try FileManager.default.attributesOfItem(atPath: output.path)[.modificationDate] as? Date
    #expect(
      try await LibraryCoverThumbnailGenerator().ensureThumbnail(
        sourceFile: source, destinationFile: output, variant: .Grid) == output)
    #expect(try Data(contentsOf: output) == bytes)
    #expect(
      try FileManager.default.attributesOfItem(atPath: output.path)[.modificationDate] as? Date
        == before)
  }
}
