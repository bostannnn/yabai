import SwiftUI
import Testing
@testable import YabaiUI

/// AppGround.kt's dot grid (a dot at the centre of each tile) and scanlines (a line at the top of each band).
@Suite(.serialized) @MainActor
struct GroundPatternRenderTests {
    private func alphas(_ theme: AppTheme, size: Int) throws -> (Int, Int) -> UInt8 {
        let renderer = ImageRenderer(content: AppGround().frame(width: CGFloat(size), height: CGFloat(size)).appTheme(theme))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { data in
            let context = try #require(CGContext(data: data.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                                 bytesPerRow: image.width * 4, space: space,
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let width = image.width
        return { x, y in bytes[(y * width + x) * 4 + 3] }
    }

    @Test func terminal95DrawsADotAtEachTileCentre() throws {
        let alpha = try alphas(DesignTokens.terminal95, size: 32)
        for (x, y) in [(8, 8), (24, 8), (8, 24), (24, 24)] {
            #expect(max(alpha(x, y), alpha(x - 1, y - 1)) > 0, "dot near (\(x), \(y))")
        }
        for (x, y) in [(0, 0), (16, 16), (3, 12), (12, 3)] {
            #expect(alpha(x, y) == 0, "clear at (\(x), \(y))")
        }
    }

    @Test func vhsNightDrawsALineEveryTwoPoints() throws {
        let alpha = try alphas(DesignTokens.vhsNight, size: 8)
        for x in [0, 3, 7] {
            #expect([0, 2, 4, 6].allSatisfy { alpha(x, $0) > 0 }, "lines in column \(x)")
            #expect([1, 3, 5, 7].allSatisfy { alpha(x, $0) == 0 }, "gaps in column \(x)")
        }
    }

    @Test func crimsonCourtHasNoGround() throws {
        let alpha = try alphas(DesignTokens.crimsonCourt, size: 8)
        #expect((0..<8).allSatisfy { x in (0..<8).allSatisfy { alpha(x, $0) == 0 } })
    }
}
