import CoreGraphics
import MetalKit
import Testing

@testable import FeatureReaderCore

@MainActor struct PageCurlMetalTest {
  @Test("Added: uniforms match the Kotlin Canvas for a forward turn") func uniforms() throws {
    let turn = try #require(
      buildPageCurlTurn(
        target: .Next, paperBounds: .init(left: 100, top: 0, right: 500, bottom: 600),
        bookBounds: .init(left: 0, top: 0, right: 600, bottom: 600), outward: 1, follow: .Edge,
        backIsFacingPage: true))
    let uniforms = pageCurlUniforms(
      turn: turn, grab: .init(x: 500, y: 300), edge: .init(x: 260, y: 300),
      backTint: .init(red: 0.9, green: 0.8, blue: 0.7, alpha: 0.2))
    #expect(uniforms.paper == SIMD4(100, 0, 500, 600))
    #expect(uniforms.book == SIMD4(0, 0, 600, 600))
    // radius = 400*.12=48; distance 240 >= pi*48; bisector=380; origin=380-pi*24.
    expectNear(uniforms.origin.x, 380 - Float.pi * 24)
    expectNear(uniforms.origin.y, 300)
    #expect(uniforms.dir == SIMD2(1, 0))
    #expect(uniforms.radius == 48 && uniforms.maxRadius == 48)
    #expect(uniforms.hingeX == 100 && uniforms.backMirrored == 1)
    #expect(uniforms.backTint == SIMD4(0.9, 0.8, 0.7, 1))
    #expect(MemoryLayout<PageCurlUniforms>.stride == 96)
  }
  @Test(
    "Added: Metal compiles and renders outside flat front and the roll",
    .enabled(
      if: MTLCreateSystemDefaultDevice() != nil,
      "No Metal device is visible in this sandbox; run on the Mac outside it"))
  func pixels() throws {
    let renderer = try PageCurlMetalRenderer()
    func image(_ rgba: [UInt8]) throws -> CGImage {
      let data = Data(Array(repeating: rgba, count: 100 * 100).flatMap { $0 })
      let provider = try #require(CGDataProvider(data: data as CFData))
      return try #require(
        CGImage(
          width: 100, height: 100, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 400,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
          provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
    }
    let frames = try PageCurlFrames(
      sheetFront: image([255, 0, 0, 255]), sheetBack: image([0, 255, 0, 255]),
      revealed: image([0, 0, 255, 255]), outside: image([255, 255, 0, 255]))
    let turn = try #require(
      buildPageCurlTurn(
        target: .Next, paperBounds: .init(left: 20, top: 10, right: 90, bottom: 90),
        bookBounds: .init(left: 10, top: 10, right: 95, bottom: 95), outward: 1, follow: .Edge,
        backIsFacingPage: false))
    let uniforms = pageCurlUniforms(
      turn: turn, grab: .init(x: 90, y: 50), edge: .init(x: 60, y: 50))
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .bgra8Unorm, width: 100, height: 100, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let target = try #require(renderer.device.makeTexture(descriptor: descriptor))
    try renderer.render(
      textures: renderer.textures(frames), uniforms: uniforms, target: target,
      waitUntilCompleted: true)
    var bytes = [UInt8](repeating: 0, count: 40000)
    bytes.withUnsafeMutableBytes { buffer in
      if let address = buffer.baseAddress {
        target.getBytes(
          address, bytesPerRow: 400, from: MTLRegionMake2D(0, 0, 100, 100), mipmapLevel: 0)
      }
    }
    func pixel(_ x: Int, _ y: Int) -> [UInt8] {
      Array(bytes[(y * 100 + x) * 4..<(y * 100 + x + 1) * 4])
    }
    #expect(pixel(5, 50) == [0, 255, 255, 255])  // outside, BGRA
    #expect(pixel(25, 50) == [0, 0, 255, 255])  // flat front
    let roll = pixel(Int(uniforms.origin.x + uniforms.radius * 0.6), 50)
    #expect(roll != [0, 255, 255, 255] && roll != [0, 0, 255, 255])
    #expect(roll[3] == 255)
  }
  @Test(
    "Added (slice 49 check): frames at three times the canvas scale curl in canvas units",
    .enabled(
      if: MTLCreateSystemDefaultDevice() != nil,
      "No Metal device is visible in this sandbox; run on the Mac outside it"))
  func scaledFrames() throws {
    let renderer = try PageCurlMetalRenderer()
    let side = 300
    func image(_ rgba: [UInt8]) throws -> CGImage {
      let data = Data(Array(repeating: rgba, count: side * side).flatMap { $0 })
      let provider = try #require(CGDataProvider(data: data as CFData))
      return try #require(
        CGImage(
          width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
          provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
    }
    let frames = try PageCurlFrames(
      sheetFront: image([255, 0, 0, 255]), sheetBack: image([0, 255, 0, 255]),
      revealed: image([0, 0, 255, 255]), outside: image([255, 255, 0, 255]))
    // The turn is in canvas units (points): a 100 by 100 canvas whose frames and drawable are 300 pixels.
    let turn = try #require(
      buildPageCurlTurn(
        target: .Next, paperBounds: .init(left: 20, top: 10, right: 90, bottom: 90),
        bookBounds: .init(left: 10, top: 10, right: 95, bottom: 95), outward: 1, follow: .Edge,
        backIsFacingPage: false))
    let uniforms = pageCurlUniforms(turn: turn, grab: .init(x: 90, y: 50), edge: .init(x: 60, y: 50))
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .bgra8Unorm, width: side, height: side, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let target = try #require(renderer.device.makeTexture(descriptor: descriptor))
    try renderer.render(
      textures: renderer.textures(frames), uniforms: uniforms, target: target,
      canvasSize: CGSize(width: 100, height: 100), waitUntilCompleted: true)
    var bytes = [UInt8](repeating: 0, count: side * side * 4)
    bytes.withUnsafeMutableBytes { buffer in
      if let address = buffer.baseAddress {
        target.getBytes(
          address, bytesPerRow: side * 4, from: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0)
      }
    }
    func pixel(_ x: Int, _ y: Int) -> [UInt8] {
      Array(bytes[(y * side + x) * 4..<(y * side + x + 1) * 4])
    }
    #expect(pixel(15, 150) == [0, 255, 255, 255])  // canvas (5, 50): outside, BGRA
    #expect(pixel(75, 150) == [0, 0, 255, 255])  // canvas (25, 50): flat front
    let roll = pixel(Int((uniforms.origin.x + uniforms.radius * 0.6) * 3), 150)
    #expect(roll != [0, 255, 255, 255] && roll != [0, 0, 255, 255])
  }
}
