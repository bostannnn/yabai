import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopCoverPileRenderTest {
    private let themes = [DesignTokens.graphite, DesignTokens.paper, DesignTokens.highContrast]

    private func render(_ view: some View, _ theme: AppTheme) throws -> CGImage {
        try #require(ImageRenderer(content: view.appTheme(theme)).cgImage)
    }

    private func pixels(_ image: CGImage) throws -> Data {
        // Exclude any row padding from equality checks.
        let data = try #require(image.dataProvider?.data)
        let bytes = try #require(CFDataGetBytePtr(data))
        var result = Data()
        for row in 0..<image.height {
            result.append(bytes + row * image.bytesPerRow, count: image.width * image.bitsPerPixel / 8)
        }
        return result
    }

    @Test func fieldHasTwoPoolsAndDoesNotMirror() throws {
        let tones = loopCoverTonesOf(hue: 230)
        for theme in themes {
            let field = LoopCoverField(tones: tones).frame(width: 200, height: 200)
            let image = try render(field, theme)
            let rtl = try render(field.environment(\.layoutDirection, .rightToLeft), theme)
            let data = try pixels(image)
            #expect(try pixels(rtl) == data)
            try #require(image.bitsPerPixel == 32 && image.width == 200 && image.height == 200)
            func light(_ x: Int, _ y: Int) -> Int {
                let start = (y * 200 + x) * 4
                return data[start..<(start + 3)].reduce(0) { $0 + Int($1) }
            }
            if theme.id == .highContrast {
                var environment = EnvironmentValues()
                environment.appTheme = theme
                let raised = try render(environment.loopColors.raised.frame(width: 200, height: 200), theme)
                #expect(try pixels(raised) == data)
            } else {
                #expect(light(164, 8) > light(8, 8))
                #expect(light(8, 80) > light(8, 8))
                #expect(light(8, 8) > light(8, 199))
            }
        }
    }

    @Test func pileAtRestHalfwayAndGathered() throws {
        for theme in themes {
            let pile = AppCoverPileState(count: 8)
            func picture(_ gathered: Float = 0) throws -> Data {
                let view = AppCoverPile(state: pile, count: 8, coverSize: CGSize(width: 100, height: 150),
                                        gathered: { gathered }) { _ in Color.white }
                    .frame(width: 360).padding(.vertical, 80)
                let image = try render(view, theme)
                try #require(image.width == 360 && image.height == 310 && image.bitsPerPixel == 32)
                return try pixels(image)
            }
            let rest = try picture()
            let gathered = try picture(1)
            func alpha(_ data: Data, _ x: Int, _ y: Int) -> UInt8 { data[(y * 360 + x) * 4 + 3] }
            #expect(alpha(rest, 90, 155) > 0)
            #expect(alpha(gathered, 90, 155) < alpha(rest, 90, 155))
            #expect(alpha(rest, 180, 155) == 255)
            #expect(alpha(rest, 180, 309) == 0)
            #expect((alpha(rest, 180, 245) > 0) == (theme.id != .highContrast))
            pile.take()
            pile.pull(0.5 * pileStep)
            let half = try picture()
            #expect(alpha(half, 180, 155) < 255)
            #expect(alpha(half, 127, 155) == 255 && alpha(half, 233, 155) == 255)
        }
    }

    @Test func theNextBookLiesOnTheLeftInRightToLeftLayouts() throws {
        for rtl in [true, false] {
            let view = AppCoverPile(state: AppCoverPileState(count: 2), count: 2,
                                    coverSize: CGSize(width: 100, height: 150)) { _ in Color.white }
                .frame(width: 300).environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
            let image = try render(view, DesignTokens.highContrast)
            try #require(image.width == 300 && image.height == 150 && image.bitsPerPixel == 32)
            let data = try pixels(image)
            #expect(data[(75 * 300 + 65) * 4 + 3] == (rtl ? 255 : 0))
            #expect(data[(75 * 300 + 235) * 4 + 3] == (rtl ? 0 : 255))
        }
    }

    @Test func aShorterListIsSafeBeforeTheCountChangeIsDelivered() throws {
        let pile = AppCoverPileState(count: 12, front: 10)
        var requests: [Int] = []
        func request(_ index: Int) -> Color {
            requests.append(index)
            return .orange
        }
        for count in [2, 0] {
            requests = []
            let view = AppCoverPile(state: pile, count: count, coverSize: CGSize(width: 96, height: 144),
                                    shape: { index in
                                        requests.append(index)
                                        return AppCoverShape()
                                    }, cover: request)
            _ = try render(view.frame(width: 320), DesignTokens.graphite)
            #expect(Set(requests) == Set(0..<count))
        }
    }

    // The pre-slice modifier drawn independently, including its original strokes, offsets and shadow.
    private func original(_ cover: some View, theme: AppTheme) -> some View {
        ZStack {
            ForEach([2, 1], id: \.self) { layer in
                cover.overlay {
                    AppCoverShape(comic: true).fill(AppBookType.coverShadow.opacity(layer == 2 ? 0.55 : 0.35))
                }.overlay {
                    AppCoverShape(comic: true).stroke(theme.colors[.background].color, lineWidth: AppLayout.hairline)
                }.offset(x: CGFloat(layer) * 4, y: CGFloat(layer) * 4)
            }
            cover
        }
    }

    @Test func defaultComicPileIsPixelIdenticalAndRealIssuesReplaceOnlyTheirLayer() throws {
        for theme in themes {
            let cover = Color.green.frame(width: 64, height: 96).modifier(LoopJacket(comic: true))
            let red = Image(decorative: try render(Color.red.frame(width: 80, height: 60), theme), scale: 1)
            let blue = Image(decorative: try render(Color.blue.frame(width: 40, height: 110), theme), scale: 1)
            for rtl in [true, false] {
                // Shadows dither by up to 1 per channel from one render to the next (see coverShadingIsNeutralAndThemeIndependent).
                func same(_ one: Data, _ other: Data) -> Bool {
                    one.count == other.count && zip(one, other).allSatisfy { abs(Int($0) - Int($1)) <= 1 }
                }
                func picture(_ view: some View) throws -> Data {
                    let framed = view.padding(28).environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
                    return try pixels(render(framed, theme))
                }
                let before = try picture(original(cover, theme: theme))
                let current = try picture(cover.comicPile())
                #expect(same(before, current))
                // The issues show at the end side: 120 wide, the cover from 28 to 92.
                #expect((current[(80 * 120 + 97) * 4 + 3] == 255) == !rtl)
                #expect((current[(80 * 120 + 22) * 4 + 3] == 255) == rtl)
                for step in [ComicPileStep.close, .wide] {
                    let empty = try picture(cover.comicPile(step: step))
                    let one = try picture(cover.comicPile(step: step, issues: [red, nil]))
                    let both = try picture(cover.comicPile(step: step, issues: [red, blue]))
                    #expect(!same(empty, one) && !same(one, both))
                    #expect(same(try picture(cover.comicPile(step: step, issues: [nil, nil])), empty))
                    let far = (124 + Int(step.down) + 2) * 120 * 4
                    #expect(same(Data(empty[far..<(far + 480)]), Data(one[far..<(far + 480)])))
                    #expect(one[far..<(far + 480)] != both[far..<(far + 480)])
                }
            }
        }
    }
}
