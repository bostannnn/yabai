import CoreGraphics
import Foundation
import ImageIO
import Synchronization
import Testing

@testable import FeatureLibraryCovers

final class CoverTestFiles: Sendable {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  var files: URL { root.appendingPathComponent("files") }
  var cache: URL { root.appendingPathComponent("cache") }
  var store: PersistentRemoteCoverStore {
    PersistentRemoteCoverStore(filesDirectory: files, cacheDirectory: cache)
  }
  deinit { try? FileManager.default.removeItem(at: root) }
  func write(_ file: URL, _ bytes: Data = Data([1, 2, 3, 4])) throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try bytes.write(to: file)
  }
  func image(
    _ file: URL, width: Int = 6, height: Int = 9, jpeg: Bool = false, orientation: Int? = nil,
    blue: Bool = true
  ) throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
      CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.clear(CGRect(x: 0, y: 0, width: width, height: height))
    if blue {
      context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
      context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
    let bitmap = try #require(context.makeImage())
    let dest = try #require(
      CGImageDestinationCreateWithURL(
        file as CFURL, (jpeg ? "public.jpeg" : "public.png") as CFString, 1, nil))
    var properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.9]
    if let orientation { properties[kCGImagePropertyOrientation] = orientation }
    CGImageDestinationAddImage(dest, bitmap, properties as CFDictionary)
    #expect(CGImageDestinationFinalize(dest))
  }
}
func coverImage(_ file: URL) throws -> CGImage {
  let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
  return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
}
func expectBluePixel(_ image: CGImage) throws {
  let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
  let context = try #require(
    CGContext(
      data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
  context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
  let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
  #expect(bytes[0] < 15 && bytes[1] < 15 && bytes[2] > 240 && bytes[3] == 255)
}
actor CoverGate {
  private var opened = false
  private var waiters: [CheckedContinuation<Void, Never>] = []
  func wait() async {
    if opened { return }
    await withCheckedContinuation { waiters.append($0) }
  }
  func open() {
    opened = true
    let pending = waiters
    waiters = []
    for waiter in pending { waiter.resume() }
  }
}
