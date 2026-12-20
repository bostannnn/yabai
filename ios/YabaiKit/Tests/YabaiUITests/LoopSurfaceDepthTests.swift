import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopSurfaceDepthTests {
    @Test func cssAxisProjectsCornersOnTallSheetsAndWideTabs() {
        for (size, angle, stop) in [(CGSize(width: 402, height: 516), CGFloat(168), CGFloat(0.46)),
                                    (CGSize(width: 358, height: 44), CGFloat(167), CGFloat(1)),
                                    (CGSize(width: 395, height: 950), CGFloat(168), CGFloat(0.46))] {
            let axis = LoopGradientAxis(degrees: angle, size: size, stop: stop)
            let x = (axis.end.x - axis.start.x) * size.width
            let y = (axis.end.y - axis.start.y) * size.height
            let length = hypot(x, y)
            #expect(abs(atan2(x, -y) * 180 / .pi - angle) < 0.0001)
            let projected = (size.width * x + size.height * y) / length
            #expect(abs(length / projected - stop) < 0.0001)
            #expect(abs(axis.start.x + x / size.width / (2 * stop) - 0.5) < 0.0001)
            #expect(abs(axis.start.y + y / size.height / (2 * stop) - 0.5) < 0.0001)
        }
        let empty = LoopGradientAxis(degrees: 168, size: .zero)
        #expect(empty.start == .top && empty.end == .bottom)
    }

    @Test func phoneReaderAndCatalogUseIndependentShadows() {
        let graphite = EnvironmentValues().loopColors
        let reader = LoopSurfaceDepth(colors: graphite, oled: false, increasedContrast: false, readerPhone: true)
        let catalog = LoopSurfaceDepth(colors: graphite, oled: false, increasedContrast: false, readerPhone: false)
        #expect(!reader.flat && !catalog.flat)
        #expect(reader.highlight == graphite.hair && reader.edge == graphite.hair)
        #expect(reader.radius == 27 && reader.offset == -16)
        #expect(catalog.radius == 32 && catalog.offset == 12)
        #expect(catalog.highlight == Color.white.opacity(11.0 / 255))
        #expect(AppSheetMetrics.dim == 0.22)
    }

    @Test func oledAndContrastKeepOpaqueEdgesWithoutShadows() throws {
        for id: AppThemeID in [.oled, .highContrast, .paper] {
            let colors = try #require(LoopColors.palettes[id])
            let depth = LoopSurfaceDepth(colors: colors, oled: id == .oled, increasedContrast: id == .paper, readerPhone: true)
            #expect(depth.flat)
            #expect(depth.radius == 0 && depth.shadow == Color.clear && depth.highlight == Color.clear)
            #expect(depth.edge == colors.onBackground.opacity(id == .oled ? 0.18 : 0.75))
        }
    }
}
