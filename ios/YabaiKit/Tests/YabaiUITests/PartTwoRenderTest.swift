import SwiftUI
import Testing
import ImageIO
import UniformTypeIdentifiers
@testable import YabaiUI

@Suite(.serialized) @MainActor
struct PartTwoRenderTest {
    struct Raster {
        let width: Int; let height: Int; let bytes: [UInt8]
        func pixel(_ x: Int, _ y: Int) -> [UInt8] { Array(bytes[(y * width + x) * 4..<(y * width + x + 1) * 4]) }
        func crop(_ rect: CGRect) -> [UInt8] {
            (Int(rect.minY)..<Int(rect.maxY)).flatMap { y in (Int(rect.minX)..<Int(rect.maxX)).flatMap { pixel($0, y) } }
        }
        func columns(y: Int) -> [Int] { (0..<width).filter { pixel($0, y)[3] > 200 } }
    }
    private func render<V: View>(_ view: V, theme: AppTheme = DesignTokens.paper, width: CGFloat? = nil, height: CGFloat? = nil) throws -> Raster {
        // Static rasters use the SDK's writable Reduce Motion backing key; entrance motion is tested in a live host.
        let renderer = ImageRenderer(content: view.appTheme(theme).environment(\._accessibilityReduceMotion, true))
        renderer.scale = 1; renderer.proposedSize = ProposedViewSize(width: width, height: height)
        let image = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { data in
            let context = try #require(CGContext(data: data.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                               bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return Raster(width: image.width, height: image.height, bytes: bytes)
    }
    @Test func reducedMotionKeepsIndeterminateProgressVisible() throws {
        let pending = try render(AppProgressBar(fraction: nil), width: 200)
        let empty = try render(AppProgressBar(fraction: 0), width: 200)
        let full = try render(AppProgressBar(fraction: 1), width: 200)
        #expect(pending.pixel(100, 2) == full.pixel(100, 2))
        #expect(pending.pixel(100, 2) != empty.pixel(100, 2))
        #expect(pending.pixel(160, 2) == empty.pixel(160, 2))
    }

    @Test func settingsAndSheetValueMinimumHeights() throws {
        for theme in [DesignTokens.paper, DesignTokens.graphite] {
            #expect(try render(AppSettingsRow("Font", value: "Manrope"), theme: theme, width: 393).height == 64)
            #expect(try render(AppSettingsRow("Font", value: "Manrope", sheetValue: true), theme: theme, width: 393).height == 52)
            #expect(try render(AppSettingsRow("Font", value: "Manrope", onClick: {}, sheetValue: true), theme: theme, width: 393).height == 52)
            #expect(try render(AppCheckRow("English", checked: true, count: 42) {}, theme: theme, width: 393).height == 52)
            #expect(try render(AppCheckRow("London", checked: false, indent: true) {}, theme: theme, width: 393).height == 52)
            #expect(try render(AppSettingsRow("Sync", supporting: "Ready", icon: .Download), theme: theme, width: 393).height >= 64)
        }
    }
    @Test func bookRowCoverAndTextMetrics() throws {
        let row = AppBookRow("Lantern", cover: { Color.green }, supporting: { AppBookRowLine("M. Wren") })
        let image = try render(row, width: 300)
        #expect(image.height == 80)
        let green = try render(Color.green.frame(width: 1, height: 1)).pixel(0, 0)
        #expect((0..<image.width).filter { image.pixel($0, 40) == green } == Array(0..<40))
        // Compare actual glyphs/line boxes against independent system-specified font metrics.
        let title = try render(Text("Lantern").appTextStyle(DesignTokens.Typography.rowTitle.adjusted(size: 15, lineHeight: 20, weight: 600))
            .frame(width: 246, height: 20, alignment: .leading))
        let line = try render(Text("M. Wren").appTextStyle(DesignTokens.Typography.bodySmall.adjusted(size: 13, lineHeight: 18))
            .foregroundStyle(DesignTokens.paper.colors.onSurfaceVariant.color).frame(width: 246, height: 18, alignment: .leading))
        #expect(image.crop(CGRect(x: 54, y: 21, width: 246, height: 20)) == title.bytes)
        #expect(image.crop(CGRect(x: 54, y: 41, width: 246, height: 18)) == line.bytes)
    }
    @Test func rangeSliderHandlesAndFillMirrorInRTL() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppRangeSlider(values: .constant(0.2...0.55), label: "Pages").environment(\.layoutDirection, direction), width: 300)
            #expect(image.height == 40)
            let primary = try render(DesignTokens.paper.colors.primary.color.frame(width: 1, height: 1)).pixel(0, 0)
            let track = try render(DesignTokens.paper.colors.surfaceContainerHighest.color.frame(width: 1, height: 1)).pixel(0, 0)
            let inside = direction == .leftToRight ? 110 : 190, outside = direction == .leftToRight ? 220 : 80
            #expect(image.pixel(inside, 20) == primary); #expect(image.pixel(outside, 20) == track)
            let centers = [0.2, 0.55].map { 296 * (direction == .rightToLeft ? 1 - $0 : $0) + 2 }
            for center in centers { #expect(image.pixel(Int(center), 8)[3] == 255) }
            #expect(image.columns(y: 8).count >= 6 && image.columns(y: 8).count <= 10)
        }
    }
    @Test func sliderScaleLabelsMirrorInRTL() throws {
        let ltr = try render(AppSliderScale(marks: [(0, "0"), (1, "1000+")]), width: 300)
        let rtl = try render(AppSliderScale(marks: [(0, "0"), (1, "1000+")]).environment(\.layoutDirection, .rightToLeft), width: 300)
        func ink(_ raster: Raster, from: Int, to: Int) -> Int {
            (0..<raster.height).reduce(0) { count, y in count + (from..<to).filter { raster.pixel($0, y)[3] > 100 }.count }
        }
        #expect(ink(ltr, from: 0, to: 50) < ink(ltr, from: 250, to: 300))
        #expect(ink(rtl, from: 0, to: 50) > ink(rtl, from: 250, to: 300))
    }
    @Test func histogramReversesSlotsAndUsesSquareRootHeights() throws {
        let ltr = try render(AppHistogram(counts: [0, 1, 4], highlighted: 1...2), width: 304)
        let rtl = try render(AppHistogram(counts: [0, 1, 4], highlighted: 1...2).environment(\.layoutDirection, .rightToLeft), width: 304)
        #expect(ltr.height == 56); #expect(ltr.pixel(50, 40)[3] == 0)
        #expect(ltr.pixel(150, 27)[3] == 0); #expect(ltr.pixel(150, 28)[3] == 255); #expect(ltr.pixel(250, 1)[3] == 255)
        #expect(rtl.pixel(50, 1)[3] == 255); #expect(rtl.pixel(250, 40)[3] == 0)
    }
    @Test func letterStripCompactHeightAndReorderHandlesInBothDirections() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let strip = try render(AppLetterStrip(letters: ["#", "A", "B"], present: ["A"], current: "A", onLetter: { _ in }).environment(\.layoutDirection, direction))
            #expect(strip.width == 18); #expect(strip.height == 45)
            let state = AppReorderState { _, _ in }
            let handle = try render(AppReorderHandleIcon(state: state, index: 0, label: "Source").environment(\.layoutDirection, direction))
            #expect(handle.width == 40); #expect(handle.height == 40)
            let expected = try render(AppIcon(.DragHandle).foregroundStyle(DesignTokens.paper.colors.onSurfaceVariant.color).frame(width: 40, height: 40).environment(\.layoutDirection, direction))
            #expect(handle.bytes == expected.bytes)
            let row = try render(AppSettingsRow("Source", showChevron: false, leading: { AppReorderHandleIcon(state: state, index: 0, label: "Source") }).environment(\.layoutDirection, direction), width: 300)
            let rect = CGRect(x: direction == .leftToRight ? 12 : 248, y: (row.height - 40) / 2, width: 40, height: 40)
            #expect(row.crop(rect) == handle.bytes)
        }
    }
    @Test func activeLetterBubbleRendersOnTheInnerSideInRTL() throws {
        let primary = try render(DesignTokens.paper.colors.primary.color.frame(width: 1, height: 1)).pixel(0, 0)
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppLetterStripFace(letters: ["#", "A", "B"], present: ["A"], current: "A", touched: "A", letterHeight: 15)
                .padding(.horizontal, 80).padding(.vertical, 20).environment(\.layoutDirection, direction))
            #expect(image.pixel(direction == .leftToRight ? 20 : 158, 40) == primary)
            #expect(image.pixel(direction == .leftToRight ? 158 : 20, 40)[3] == 0)
        }
    }
    @Test func formRowStacksOnPhoneAndMirrorsWideControls() throws {
        #expect(try render(AppFormRow("Font") { Color(red: 1, green: 0, blue: 0).frame(height: 40) }, width: 393).height == 84)
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppFormRow("Font") { Color(red: 1, green: 0, blue: 0).frame(height: 40) }.environment(\.layoutDirection, direction), width: 600)
            #expect(image.height == 64)
            #expect(image.pixel(direction == .leftToRight ? 570 : 30, 30) == [255, 0, 0, 255])
            #expect(image.pixel(direction == .leftToRight ? 30 : 570, 40)[0] != 255 || image.pixel(direction == .leftToRight ? 30 : 570, 40)[3] == 0)
        }
    }
    @Test func tilesShareTheTallestRowHeight() throws {
        let tiles = [AppTile(key: "long", label: "A much longer title", supporting: "12"), AppTile(key: "short", label: "Short", supporting: "4")]
        let image = try render(AppTileGrid(tiles: tiles, onTileClick: { _ in }), width: 260)
        #expect(image.height >= 70)
        #expect(image.pixel(30, 3) == image.pixel(164, 3))
        #expect(image.pixel(30, image.height - 4) == image.pixel(164, image.height - 4))
    }
    @Test func coverStackFansTowardTheEndInBothDirections() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppCoverStack("Series", coverCount: 3, selected: false, onClick: {}) { index in
                [Color(red: 1, green: 0, blue: 0), Color(red: 0, green: 1, blue: 0), Color(red: 0, green: 0, blue: 1)][index]
            }.environment(\.layoutDirection, direction))
            #expect(image.pixel(direction == .leftToRight ? 10 : 86, 40) == [255, 0, 0, 255])
            let back = image.pixel(direction == .leftToRight ? 78 : 18, 40)
            #expect(back[0] == 0 && back[3] == 255)
        }
    }
    @Test func coverMosaicUsesFirstCoverUntilFourAndEmptyDrawsGround() throws {
        func mosaic(_ count: Int) -> some View { AppListCover(count: count) { index in [Color(red: 1, green: 0, blue: 0), Color(red: 0, green: 1, blue: 0), Color(red: 0, green: 0, blue: 1), Color(red: 1, green: 1, blue: 0)][index] }.frame(width: 40) }
        let zero = try render(mosaic(0)), one = try render(mosaic(1)), three = try render(mosaic(3)), four = try render(mosaic(4))
        #expect(zero.width == 40 && zero.height == 60); #expect(one.bytes == three.bytes)
        #expect(one.pixel(10, 10) == [255, 0, 0, 255]); #expect(four.pixel(10, 10) == one.pixel(10, 10))
        #expect(four.pixel(30, 10) != four.pixel(10, 10)); #expect(four.pixel(10, 45) == [0, 0, 255, 255])
        #expect(zero.pixel(20, 30) == (try render(DesignTokens.paper.colors.surfaceContainerHigh.color.frame(width: 1, height: 1))).pixel(0, 0))
    }
    @Test func floatingPanelPortraitAndLandscapeFrames() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let portrait = try render(AppFloatingPanel(visible: true, title: "Settings", onDismissRequest: {}, showsScrim: false) {
                Color(red: 1, green: 0, blue: 0).frame(height: 200)
            }.environment(\.layoutDirection, direction), width: 393, height: 852)
            #expect(portrait.width == 393 && portrait.height == 852)
            #expect(portrait.pixel(190, 574)[3] < 64)
            #expect(portrait.pixel(190, 576)[3] == 255)
            #expect(portrait.pixel(190, 800) == [255, 0, 0, 255])
            let landscape = try render(AppFloatingPanel(visible: true, title: "Settings", onDismissRequest: {}, topBarInset: 64, showsScrim: false) {
                Color(red: 1, green: 0, blue: 0).frame(height: 200)
            }.environment(\.layoutDirection, direction), width: 852, height: 393)
            let right = direction == .leftToRight
            let center = right ? 670 : 182
            #expect(landscape.pixel(right ? 490 : 362, 200)[3] < 64)
            #expect(landscape.pixel(right ? 494 : 358, 200)[3] == 255)
            #expect(landscape.pixel(center, 63)[3] < 64)
            #expect(landscape.pixel(center, 65)[3] == 255)
            #expect(landscape.pixel(center, 200) == [255, 0, 0, 255])
        }
    }
    @Test func floatingPanelCapsLongContentAtSeventyPercent() throws {
        let image = try render(AppFloatingPanel(visible: true, title: "Contents", onDismissRequest: {}, showsScrim: false) {
            Color(red: 1, green: 0, blue: 0).frame(height: 1000)
        }, width: 393, height: 852)
        #expect(image.pixel(190, 254)[3] < 64); #expect(image.pixel(190, 257)[3] == 255)
    }
    @Test func anchoredCardRendersAtMeasuredPlacement() throws {
        let image = try render(AppAnchoredCard(anchor: CGRect(x: 180, y: 100, width: 40, height: 20), onDismissRequest: {}) {
            Color(red: 1, green: 0, blue: 0).frame(width: 100, height: 50)
        }, width: 400, height: 600)
        #expect(image.pixel(150, 152) == [255, 0, 0, 255])
        #expect(image.pixel(249, 201) == [255, 0, 0, 255])
        #expect(image.pixel(200, 80)[3] == 0)
    }
    @Test func anchoredCardUsesPhysicalAnchorCoordinatesInRTL() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppAnchoredCard(anchor: CGRect(x: 20, y: 100, width: 40, height: 20), onDismissRequest: {}) {
                Color(red: 1, green: 0, blue: 0).frame(width: 100, height: 50)
            }.environment(\.layoutDirection, direction), width: 400, height: 600)
            #expect(image.pixel(40, 170) == [255, 0, 0, 255]); #expect(image.pixel(300, 170)[3] == 0)
        }
    }
    @Test func tabPillSearchAndNoticeGeometry() throws {
        #expect(try render(AppTabPill("Finished", selected: true, count: 1474) {}).height == 36)
        let field = AppSearchPanel(query: .constant("lantern"), placeholder: "Search", onDismissRequest: {}) { EmptyView() }.fieldRow
        // The Loop search panel stacks the closeable header above a full field.
        let header = AppPanelHeader("Search", onClose: {}, closeContentDescription: "Close search")
        let headerHeight = try render(header, width: 393).height
        let row = try render(field, width: 393)
        #expect(row.height == headerHeight + Int(AppSearchFieldDefaults.height + AppLayout.headingGap))
        // The Loop notice wraps its text and uses 16 points above and below a 22-point line.
        let notice = try render(AppToast(message: AppToastMessage(text: "Added", actionLabel: "Undo")), width: 360)
        #expect(notice.height == 54)
        #expect(notice.width < 360)
        let plain = try render(AppToast(message: AppToastMessage(text: "Library up to date")), width: 360)
        #expect(plain.height == 54)
        #expect(plain.width < 360)
        #expect(try render(AppSnackbar(message: AppSnackbarMessage(text: "Updated", actionLabel: "Open"), actionContentColor: DesignTokens.paper.colors.inverseOnSurface.color), width: 360).height == 48)
    }
    @Test func galleryPartTwoSnapshots() throws {
        let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/ui-kit-renders")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for theme in [DesignTokens.paper, DesignTokens.graphite] {
            let renderer = ImageRenderer(content: AppBackground { KitGalleryPartTwo(snapshot: true).padding(16) }.frame(width: 393).appTheme(theme).environment(\._accessibilityReduceMotion, true))
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            #expect(image.width == 393 && image.height > 2000)
            let destination = try #require(CGImageDestinationCreateWithURL(output.appendingPathComponent("gallery-part2-\(theme.id.rawValue).png") as CFURL, UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, nil); #expect(CGImageDestinationFinalize(destination))
        }
    }
}
