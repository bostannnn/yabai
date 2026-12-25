import SwiftUI
import Testing
@testable import YabaiUI

@Suite(.serialized) @MainActor
struct FixRoundOneRenderTest {
    private struct Raster {
        let width: Int
        let height: Int
        let bytes: [UInt8]
        func pixel(_ x: Int, _ y: Int) -> [UInt8] {
            Array(bytes[(y * width + x) * 4..<(y * width + x + 1) * 4])
        }
        func opaqueColumns(y: Int) -> [Int] { (0..<width).filter { pixel($0, y)[3] > 200 } }
        var bounds: CGRect {
            let points = (0..<height).flatMap { y in opaqueColumns(y: y).map { CGPoint(x: $0, y: y) } }
            guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
                  let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else { return .zero }
            return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        }
    }
    private func render<V: View>(_ view: V, theme: AppTheme = DesignTokens.paper,
                                 proposal: ProposedViewSize = .unspecified) throws -> Raster {
        let renderer = ImageRenderer(content: view.appTheme(theme))
        renderer.scale = 1; renderer.proposedSize = proposal
        let image = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(data: buffer.baseAddress, width: image.width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: image.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return Raster(width: image.width, height: image.height, bytes: bytes)
    }
    @Test func centredRowKeepsMultipleAndEmptySlots() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let row = AppTopBarCentredRow(centreMaxWidth: 100) {
                Button {} label: { Color(red: 1, green: 0, blue: 0).frame(width: 24, height: 24) }.buttonStyle(.plain)
            } trailing: {
                Button {} label: { Color(red: 0, green: 1, blue: 0).frame(width: 24, height: 24) }.buttonStyle(.plain)
                Button {} label: { Color(red: 0, green: 0, blue: 1).frame(width: 24, height: 24) }.buttonStyle(.plain)
            } centre: { Color(red: 1, green: 1, blue: 0).frame(height: 24) }
            let image = try render(row.environment(\.layoutDirection, direction), proposal: .init(width: 380, height: nil))
            let y = image.height / 2
            #expect(image.pixel(direction == .leftToRight ? 12 : 368, y) == [255, 0, 0, 255])
            #expect(image.pixel(direction == .leftToRight ? 368 : 12, y) == [0, 0, 255, 255])
            #expect(image.pixel(direction == .leftToRight ? 344 : 36, y)[1] > 100)
            #expect(image.pixel(190, y) == [255, 255, 0, 255])
        }
        let empty = try render(AppTopBarCentredRow(centreMaxWidth: 100) {} trailing: {
            Color(red: 0, green: 0, blue: 1).frame(width: 24, height: 24)
        } centre: { Color(red: 1, green: 0, blue: 0).frame(height: 24) }, proposal: .init(width: 380, height: nil))
        #expect(empty.pixel(368, empty.height / 2) == [0, 0, 255, 255])
        #expect(empty.pixel(190, empty.height / 2) == [255, 0, 0, 255])
        let noCentre = try render(AppTopBarCentredRow {
            Color(red: 1, green: 0, blue: 0).frame(width: 24, height: 24)
        } trailing: {} centre: {}, proposal: .init(width: 380, height: nil))
        #expect(noCentre.pixel(12, noCentre.height / 2) == [255, 0, 0, 255])
    }
    @Test func sliderThumbAndFillShareDirection() throws {
        for value in [0.25, 0.75] { for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let image = try render(AppSlider(value: .constant(value), label: "Size")
                .environment(\.layoutDirection, direction), proposal: .init(width: 300, height: nil))
            let expectedX = Int((300 - 4) * (direction == .rightToLeft ? 1 - value : value))
            #expect(image.opaqueColumns(y: 8) == Array(expectedX..<expectedX + 4))
            let fillX = direction == .leftToRight ? 20 : 280
            let trackX = direction == .leftToRight ? 280 : 20
            let primary = try render(DesignTokens.paper.colors[.primary].color.frame(width: 1, height: 1))
            let track = try render(DesignTokens.paper.colors[.surfaceContainerHighest].color.frame(width: 1, height: 1))
            #expect(image.pixel(fillX, 20) == primary.pixel(0, 0))
            #expect(image.pixel(trackX, 20) == track.pixel(0, 0))
        } }
    }
    @Test func pressAndHeaderInheritCallerForeground() throws {
        let colour = DesignTokens.paper.colors[.error].color
        let expected = try render(colour.frame(width: 1, height: 1)).pixel(0, 0)
        // A 1.75-unit outline has no fully opaque pixel at 1x. Use the filled star
        // for exact ink checks and separately verify the hollow Stop stroke.
        let stop = try render(AppIconButton(.Stop, label: "Stop") {}.foregroundStyle(colour))
        #expect(stop.pixel(20, 20)[3] == 0)
        #expect(stop.pixel(15, 20)[3] > 0)
        let icon = try render(AppIconButton(.Star, label: "Star") {}.foregroundStyle(colour))
        #expect(icon.pixel(20, 20) == expected)
        let header = try render(AppPanelHeader(nil, actions: {
            AppIconButton(.Star, label: "Star") {}
        }).foregroundStyle(colour), proposal: .init(width: 300, height: nil))
        #expect(header.bytes.enumerated().filter { $0.offset % 4 == 3 && $0.element == 255 }.count > 0)
        let opaquePixels: [[UInt8]] = (0..<header.height).flatMap { y -> [[UInt8]] in
            (0..<header.width).map { header.pixel($0, y) }.filter { $0[3] == 255 }
        }
        #expect(!opaquePixels.isEmpty && opaquePixels.allSatisfy { $0 == expected })
    }
    @Test func buttonsAndHeaderAcceptComputedColourOverrides() throws {
        // Deliberately not palette tokens: a caller can compute these from cover art.
        let ink = Color(red: 0.8, green: 0.2, blue: 0.1)
        let ground = Color(red: 0.1, green: 0.3, blue: 0.7)
        let expectedInk = try render(ink.frame(width: 1, height: 1)).pixel(0, 0)
        let expectedGround = try render(ground.frame(width: 1, height: 1)).pixel(0, 0)
        let buttons: [AnyView] = [
            AnyView(AppButton("Continue", containerColor: ground, contentColor: ink) {}),
            AnyView(AppTonalButton("Later", containerColor: ground, contentColor: ink) {}),
            AnyView(AppTextButton("Clear", containerColor: ground, contentColor: ink) {}),
            AnyView(AppButton("Outline", kind: .outlined, containerColor: ground, contentColor: ink) {}),
            AnyView(AppIconButton(.Star, label: "Star", containerColor: ground, contentColor: ink) {}),
            AnyView(AppTonalIconButton(.Star, label: "Star", containerColor: ground, contentColor: ink) {}),
            AnyView(Button {} label: { AppIcon(.Star).frame(width: 40, height: 40) }
                .buttonStyle(AppPress(containerColor: ground, contentColor: ink)))
        ]
        for button in buttons {
            let image = try render(button.foregroundStyle(Color.green))
            #expect(image.pixel(5, image.height / 2) == expectedGround)
            let pixels = stride(from: 0, to: image.bytes.count, by: 4).map { Array(image.bytes[$0..<$0 + 4]) }
            #expect(pixels.contains(expectedInk))
        }
        let header = try render(AppPanelHeader("Header", onBack: {}, onClose: {},
            containerColor: ground, contentColor: ink, actions: {
                AppIconButton(.Star, label: "Star") {}
            }).foregroundStyle(Color.green), proposal: .init(width: 300, height: nil))
        #expect(header.pixel(0, 0) == expectedGround)
        let pixels = stride(from: 0, to: header.bytes.count, by: 4).map { Array(header.bytes[$0..<$0 + 4]) }
        #expect(pixels.contains(expectedInk))
        #expect(!pixels.contains([0, 255, 0, 255]))
    }
    @Test func progressRingClampsAndCentresInHost() throws {
        for (width, height, diameter, expected) in [(24, 24, 40, 24), (60, 24, 40, 24), (24, 60, 40, 24), (60, 60, 40, 40)] {
            let image = try render(Color.clear.frame(width: CGFloat(width), height: CGFloat(height))
                .appProgressRing(progress: 1, diameter: CGFloat(diameter)).padding(20))
            #expect(image.bounds == CGRect(x: 20 + (width - expected) / 2, y: 20 + (height - expected) / 2,
                                           width: expected, height: expected))
        }
    }
    @Test func coverShadingIsNeutralAndThemeIndependent() throws {
        var spines: [[UInt8]] = []
        for theme in [DesignTokens.paper, DesignTokens.sepia, DesignTokens.graphite] {
            let pile = try render(Color.white.frame(width: 100, height: 100).comicPile().padding(20), theme: theme)
            let pixel = pile.pixel(126, 70)
            #expect(pixel[0] == pixel[1] && pixel[1] == pixel[2])
            #expect(abs(Int(pixel[0]) - 115) <= 1)
            let spine = try render(Color(white: 0.5).frame(width: 200, height: 100).coverSpine(), theme: theme)
            spines.append(spine.bytes)
        }
        // The gradient's rendering dithers by up to 1 per channel from one render to the next, even for the same
        // theme, so the spines are compared with that tolerance (slice 48 measured 29 of 30 renders unequal, max 1).
        for other in spines.dropFirst() {
            #expect(other.count == spines[0].count)
            #expect(zip(other, spines[0]).allSatisfy { abs(Int($0) - Int($1)) <= 1 })
        }
    }
    @Test func dialogActionsAndOrdinaryButtonsRenderAtLoopWeight() throws {
        for kind in [AppButtonKind.filled, .tonal, .destructive] {
            let expected = try render(AppButton(kind: kind, height: AppLayout.dialogButtonHeight,
                horizontalPadding: AppLayout.inset, action: {}) {
                    Text("Continue").appTextStyle(DesignTokens.Typography.button.adjusted(weight: 690))
                })
            let actual: Raster
            if kind == .tonal { actual = try render(AppDialogDismissButton("Continue") {}) }
            else { actual = try render(AppDialogConfirmButton("Continue", destructive: kind == .destructive) {}) }
            #expect(actual.width == expected.width)
            #expect(actual.bytes == expected.bytes)
        }
        let ordinary = try render(AppButton("Continue") {})
        let strong = try render(AppButton(action: {}) {
            Text("Continue").appTextStyle(DesignTokens.Typography.button.adjusted(weight: 690))
        })
        #expect(ordinary.bytes == strong.bytes)
        #expect(DesignTokens.Typography.button.weight == 690)
        #expect(AppTypography.dialogAction.weight == 690)
    }
    @Test func dialogsOwnTheirMaximumWidth() throws {
        let card = try render(AppDialogCard("Question") { Text("Body") }, proposal: .init(width: 900, height: nil))
        let list = try render(AppListDialog("Choose a list") { Text("Item") } actions: {}, proposal: .init(width: 900, height: nil))
        #expect(card.width > 0 && card.width <= 380)
        #expect(list.width > 0 && list.width <= 380)
    }
}
