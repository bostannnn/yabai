import CoreModel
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
    func render<V: View>(_ view: V, theme: AppTheme = DesignTokens.paper, width: CGFloat? = nil, height: CGFloat? = nil) throws -> Raster {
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

    @Test func openingLineStopsWithItsSegmentInTheMiddle() throws {
        let line = try render(AppMovingLine(color: .black, width: 120, height: 4, segment: 1.0 / 3, duration: 1.2))
        #expect(line.pixel(60, 2)[3] > line.pixel(20, 2)[3])
        #expect(line.pixel(20, 2) == line.pixel(100, 2))
    }

    #if os(macOS)
    @Test func readerAaFitsItsButtonAtEveryTextSize() throws {
        let button = LoopReaderAction("Aa", "Reader preferences", "settings") {}
        let normal = try render(button)
        #expect(normal.width == 44 && normal.height == 44)
        #expect(!normal.columns(y: 22).isEmpty)
        for size in DynamicTypeSize.allCases {
            let scaled = try render(button.dynamicTypeSize(size).environment(\.phonePreviewScale, size.phoneBodyPoints / 17))
            #expect(scaled.bytes == normal.bytes)
        }
    }
    #endif

    @Test func iconsScaleRoundStrokesAndKeepRatingFills() throws {
        for size: CGFloat in [18, 24, 48] {
            let actual = try render(AppIcon(.Add, size: size))
            let path = try SVGPathParser.parse("M4 12h16M12 4v16")
            let scale = size / 24
            let reference = try render(path.applying(CGAffineTransform(scaleX: scale, y: scale))
                .stroke(.foreground, style: StrokeStyle(lineWidth: 1.75 * scale, lineCap: .round, lineJoin: .round))
                .frame(width: size, height: size))
            #expect(actual.bytes == reference.bytes)
        }
        let full = try render(AppIcon(.Star))
        let half = try render(AppIcon(.StarHalf))
        let empty = try render(AppIcon(.StarBorder))
        #expect(full.pixel(14, 12)[3] == 255)
        #expect(half.pixel(9, 12)[3] == 255)
        #expect(half.pixel(14, 12)[3] == 0)
        #expect(empty.pixel(9, 12)[3] == 0)
    }

    @Test func nativeMenuImagesKeepIconSize() throws {
        for icon in [AppIcons.SelectAll, .Edit] {
            let item = AppContextAction(id: "test", title: "Test", icon: icon) {}
            let template = try #require(item.menuImage)
            #expect(template == icon.templateImage())
            let raster = try render(template)
            #expect(raster.width == 24 && raster.height == 24)
        }
        let plain = AppContextAction(id: "plain", title: "Plain") {}
        #expect(plain.menuImage == nil)
    }

    @Test func phoneDockUsesPrototypeGlyphs() {
        #expect(AppTab.lists.dockIcon == .ViewList)
        #expect(AppTab.journal.dockIcon == .History)
    }

    @Test func primaryActionsUseDedicatedEndStrokes() throws {
        for (icon, book, name) in [(AppIcons.Check, false, "check"), (.ArrowForward, false, "next"), (.MenuBook, true, "next")] {
            let actual = try render(LoopPrimaryAction("Action", icon: icon, bookAction: book) {}.endGlyph)
            let expected = try render(LoopGlyph(name, size: 19, stroke: 2.1))
            #expect(actual.width == 19 && actual.height == 19)
            #expect(actual.bytes.elementsEqual(expected.bytes))
        }
    }

    @Test func rowSheetAndPageShareHairline() throws {
        let palette = try #require(LoopColors.palettes[.paper])
        #expect(AppDivider.hairline(palette, contrast: .increased) == palette.onBackground.opacity(0.75))
        let expected = try render(palette.hair.frame(width: 1, height: 1)).pixel(0, 0)
        #expect(try render(AppDivider(), width: 120).pixel(60, 0) == expected)
        #expect(try render(AppSheetDivider().environment(\.loopSheet, true), width: 120).pixel(60, 0) == expected)
        #expect(try render(AppSettingsRowDivider(), width: 120).pixel(60, 0) == expected)
    }

    @Test func disabledMainActionAndReadingProgressUseTheirPalette() throws {
        for theme in DesignTokens.themes {
            let colors = try #require(LoopColors.palettes[theme.id])
            let button = AppButton(enabled: false, action: {}) {
                Rectangle().frame(width: 8, height: 8)
            }
            let image = try render(button, theme: theme)
            let middle = image.height / 2
            let ink = try render(colors.onDisabledAction.frame(width: 1, height: 1)).pixel(0, 0)
            let fill = try render(colors.disabledAction.frame(width: 1, height: 1)).pixel(0, 0)
            #expect(image.pixel(image.width / 2, middle) == ink)
            #expect(image.pixel(image.width / 2 - 10, middle) == fill)
            let progress = AppProgressBar(fraction: 0.5, isReadingProgress: true)
            let bar = try render(progress, theme: theme, width: 100)
            let action = try render(colors.action.frame(width: 1, height: 1)).pixel(0, 0)
            #expect(bar.pixel(20, bar.height / 2) == action)
        }
    }

    @Test func libraryStatusDropsTheWholeWordBeforeTheSourceShortens() throws {
        let target = AppLayout.iconTouchSize
        let gap = AppLayout.headingGap
        for source: CGFloat in [100, 185] {
            let ideal = source + gap + 90
            let full = LibraryHeadingLayout.widths(available: ideal, source: source, status: 90)
            #expect(full.source == source && full.status == 90)
            let compact = LibraryHeadingLayout.widths(available: ideal - 1, source: source, status: 90)
            #expect(compact.source == source && compact.status == target)
            let narrow = LibraryHeadingLayout.widths(available: 140, source: source, status: 90)
            #expect(narrow.source == 140 - gap - target && narrow.status == target)
        }
        let badge = AppStatusPill("Offline", tone: .neutral, collapsible: true)
        let mark = try render(badge, width: target)
        let dot = try render(AppStatusDot(tone: .neutral))
        #expect(mark.width == dot.width)
        #expect(try render(badge, width: 200).width > Int(target))
    }

    @Test func customSettingsContentUsesGroupInsetOnlyInsideGroup() throws {
        let line = Color.red.frame(height: 8).appSettingsRowInset()
        let outside = try render(line, width: 120)
        let inside = try render(AppSettingsGroup { line }, width: 120)
        #expect(outside.columns(y: 4) == Array(20..<100))
        #expect(inside.columns(y: 4) == Array(0..<120))
    }

    @Test func groupedRowsUseGroundWashAndFullWidthHairlines() throws {
        let group = AppSettingsGroup {
            AppSettingsRow("Plain", trailing: { Color.red.frame(width: 8, height: 8) })
            AppSettingsRowDivider()
            AppSettingsRow("Selected", selected: true)
        }
        let image = try render(group, width: 300)
        try #require(image.height == 129)
        #expect(image.pixel(150, 32)[3] == 0)
        #expect(image.pixel(291, 32)[3] == 0)
        #expect(image.pixel(299, 32)[3] == 255)
        #expect(image.pixel(0, 64)[3] > 0)
        #expect(image.pixel(0, 64) == image.pixel(299, 64))
        #expect(image.pixel(0, 65)[3] == 0)
        let palette = try #require(LoopColors.palettes[.paper])
        let wash = try render(palette.wash.frame(width: 1, height: 1))
        #expect(image.pixel(150, 97) == wash.pixel(0, 0))
    }

    @Test func settingsAndSheetValueMinimumHeights() throws {
        for theme in [DesignTokens.paper, DesignTokens.graphite] {
            #expect(try render(AppSettingsRow("Font", value: "Manrope"), theme: theme, width: 393).height == 64)
            #expect(try render(AppSettingsRow("Font", value: "Manrope", sheetValue: true), theme: theme, width: 393).height == 52)
            #expect(try render(AppSettingsRow("Font", value: "Manrope", onClick: {}, sheetValue: true), theme: theme, width: 393).height == 52)
            #expect(try render(AppCheckRow("English", checked: true, count: 42) {}, theme: theme, width: 393).height == 60)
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
        let serif = AppTextStyle(size: 15, lineHeight: 20, weight: LoopType.title.weight,
                                 letterSpacingEm: nil, family: .book, group: LoopType.title.group)
        #expect(row.titleStyle == serif)
        let title = try render(Text("Lantern").appTextStyle(serif)
            .frame(width: 246, height: 20, alignment: .leading))
        let line = try render(Text("M. Wren").appTextStyle(DesignTokens.Typography.bodySmall.adjusted(size: 13, lineHeight: 18))
            .foregroundStyle(DesignTokens.paper.colors.onSurfaceVariant.color).frame(width: 246, height: 18, alignment: .leading))
        #expect(image.crop(CGRect(x: 54, y: 21, width: 246, height: 20)) == title.bytes)
        #expect(image.crop(CGRect(x: 54, y: 41, width: 246, height: 18)) == line.bytes)
    }
    @Test func rangeSliderHandlesAndFillMirrorInRTL() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppRangeSlider(values: .constant(0.2...0.55), label: "Pages").environment(\.layoutDirection, direction), width: 300)
            #expect(image.height == 44)
            let colors = try #require(LoopColors.palettes[.paper])
            let primary = try render(colors.action.frame(width: 1, height: 1)).pixel(0, 0)
            let track = try render(colors.hair.frame(width: 1, height: 1)).pixel(0, 0)
            let inside = direction == .leftToRight ? 110 : 190, outside = direction == .leftToRight ? 220 : 80
            #expect(image.pixel(inside, 22) == primary)
            #expect(image.pixel(outside, 22) == track)
            #expect(image.pixel(inside, 19)[3] == 0 && image.pixel(inside, 24)[3] == 0)
            let centers = [0.2, 0.55].map { 276 * (direction == .rightToLeft ? 1 - $0 : $0) + 12 }
            for center in centers {
                #expect(image.pixel(Int(center), 22) == primary)
                #expect(image.pixel(Int(center), 11)[3] == 255)
                #expect(image.pixel(Int(center), 11) != primary)
                #expect(image.pixel(Int(center) + 10, 11)[3] < 100)
            }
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
        #expect(ltr.height == 92); #expect(ltr.pixel(50, 40)[3] == 0)
        #expect(ltr.pixel(150, 45)[3] == 0); #expect(ltr.pixel(150, 46)[3] == 255); #expect(ltr.pixel(250, 1)[3] == 255)
        #expect(rtl.pixel(50, 1)[3] == 255); #expect(rtl.pixel(250, 40)[3] == 0)
    }
    @Test func letterStripCompactHeightAndReorderHandlesInBothDirections() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let strip = try render(AppLetterStrip(letters: ["#", "A", "B"], present: ["A"], current: "A", onLetter: { _ in }).environment(\.layoutDirection, direction))
            #expect(strip.width == 44); #expect(strip.height == 45)
            let state = AppReorderState { _, _ in }
            let handle = try render(AppReorderHandleIcon(state: state, index: 0, label: "Source").environment(\.layoutDirection, direction))
            #expect(handle.width == 40); #expect(handle.height == 40)
            let expected = try render(AppIcon(.DragHandle, size: 22).foregroundStyle(DesignTokens.paper.colors.onSurfaceVariant.color).frame(width: 40, height: 40).environment(\.layoutDirection, direction))
            #expect(handle.bytes == expected.bytes)
            let row = try render(AppSettingsRow("Source", showChevron: false, leading: { AppReorderHandleIcon(state: state, index: 0, label: "Source") }).environment(\.layoutDirection, direction), width: 300)
            let rect = CGRect(x: direction == .leftToRight ? 11 : 249, y: (row.height - 40) / 2, width: 40, height: 40)
            #expect(row.crop(rect) == handle.bytes)
        }
    }
    @Test func letterStripUsesOnlyTheOfferedGutter() throws {
        let rail = AppLetterStrip(letters: ["A", "B"], present: ["A", "B"], current: "A", onLetter: { _ in })
        let gutter = AppLayout.gutter
        let narrow = try render(rail, width: gutter)
        #expect(narrow.width == Int(gutter))
        #expect(!AppLetterStripDefaults.acceptsStart(x: -1, width: gutter))
        #expect(AppLetterStripDefaults.acceptsStart(x: 0, width: gutter))
        #expect(AppLetterStripDefaults.acceptsStart(x: gutter - 1, width: gutter))
        #expect(!AppLetterStripDefaults.acceptsStart(x: gutter, width: gutter))
        #expect(try render(rail, width: 100).width == Int(AppLayout.minimumTouch))
    }

    @Test func shortRailStillReachesEveryLetter() throws {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)
        for (height, printed) in [(390, 26), (200, 13), (140, 9), (70, 4)] {
            let marks = AppLetterStripDefaults.marks(count: letters.count, height: CGFloat(height))
            #expect(marks.count == printed)
            let slot = CGFloat(height) / CGFloat(letters.count)
            let present = ModelStringSet(letters)
            for i in letters.indices {
                #expect(AppLetterStripDefaults.letterAt(y: slot * (CGFloat(i) + 0.5), letters: letters,
                                                       present: present, letterHeight: slot) == letters[i])
            }
            let strip = try render(AppLetterStrip(letters: letters, present: present, current: "A", onLetter: { _ in }),
                                   height: CGFloat(height))
            #expect(strip.width == 44 && strip.height == height)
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
        #expect(try render(AppFormRow("Font") { Color(red: 1, green: 0, blue: 0).frame(height: 40) }, width: 393).height == 82)
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppFormRow("Font") { Color(red: 1, green: 0, blue: 0).frame(height: 40) }.environment(\.layoutDirection, direction), width: 600)
            #expect(image.height == 64)
            #expect(image.pixel(direction == .leftToRight ? 570 : 30, 30) == [255, 0, 0, 255])
            #expect(image.pixel(direction == .leftToRight ? 30 : 570, 40)[0] != 255 || image.pixel(direction == .leftToRight ? 30 : 570, 40)[3] == 0)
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
        // The sheet's soft shadow reaches above the card. The rest of the page has no scrim.
        #expect(image.pixel(200, 20)[3] == 0)
        #expect(image.pixel(200, 80)[3] < 12)
        #expect(image.pixel(200, 125)[3] > image.pixel(200, 80)[3])
        let flat = try render(AppAnchoredCard(anchor: CGRect(x: 180, y: 100, width: 40, height: 20), onDismissRequest: {}) {
            Color(red: 1, green: 0, blue: 0).frame(width: 100, height: 50)
        }, theme: DesignTokens.oled, width: 400, height: 600)
        #expect(flat.pixel(200, 125)[3] == 0)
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
        let ground = try render(DesignTokens.paper.colors.background.color.frame(width: 1, height: 1))
        #expect(row.pixel(0, row.height - 1) == ground.pixel(0, 0))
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
