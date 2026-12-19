import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopReadingTests {
    @Test func jacketTravelIsBoundedAndStopsWithReducedMotion() {
        for top in stride(from: CGFloat(-1000), through: 1000, by: 10) {
            #expect(LoopJacketDepth.drift(top: top, reduced: true) == 0)
            let travel = LoopJacketDepth.drift(top: top, reduced: false)
            #expect((-5...12).contains(travel))
            #expect(abs(travel) <= abs(top) * 0.11)
            #expect(top * travel <= 0)
        }
    }

    @Test func pressedJacketsSettleOnTheSameSurface() {
        let home = LoopJacketDepth.lift(featured: true, pressed: false)
        let shelf = LoopJacketDepth.lift(featured: false, pressed: false)
        let contact = LoopJacketDepth.lift(featured: true, pressed: true)
        #expect(home > shelf)
        #expect(shelf > contact)
        #expect(contact == LoopJacketDepth.lift(featured: false, pressed: true))
    }

    @Test func landscapeAndAccessibility() {
        #expect(LoopReadingLayout.paneWidth(.init(width: 390, height: 844), largeType: false) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 750, height: 300), largeType: false) == 320)
        #expect(LoopReadingLayout.paneWidth(.init(width: 750, height: 300), largeType: true) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1350, height: 800), largeType: false) == 420)
    }
    @Test func largeTextLeavesRoomForTheCatalog() {
        #expect(LoopReadingLayout.paneWidth(.init(width: 1059, height: 834), largeType: true) == nil)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1060, height: 834), largeType: true) == 480)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1210, height: 834), largeType: true) == 480)
        #expect(LoopReadingLayout.paneWidth(.init(width: 1100, height: 1400), largeType: true) == nil)
    }
    @Test func monochromeJacketsKeepTheThemeOutOfTheField() {
        let black = AppCoverSwatches(ambient: -16777216, ambientSecond: -1, accent: nil)
        let white = AppCoverSwatches(ambient: -1, ambientSecond: -16777216, accent: nil)
        let blue = AppRGBA(argb: Int32(bitPattern: 0xff294cff))
        let pink = AppRGBA(argb: Int32(bitPattern: 0xffff2950))
        let silver = LoopLight.tones(black, fallback: blue)
        #expect(silver == LoopLight.tones(black, fallback: pink))
        #expect(silver != LoopLight.tones(white, fallback: blue))
        #expect(LoopLight.tones(nil, fallback: blue) != LoopLight.tones(nil, fallback: pink))
        #expect(silver.allSatisfy { Hsl.of($0.toArgb()).s < 0.4 })
    }

    @Test func readingFieldBuildsTheLoopPaletteFromOneHue() {
        let cyan = Hsl(h: 187, s: 0.9, l: 0.3).toArgb()
        let jacket = AppCoverSwatches(ambient: cyan, ambientSecond: -1, accent: nil)
        let tones = LoopLight.tones(jacket, fallback: AppRGBA(argb: -1)).map { Hsl.of($0.toArgb()) }
        let targets: [(Float, Float)] = [(187, 0.64), (209, 0.82), (168, 0.64), (194, 0.78)]
        #expect(tones.count == targets.count)
        for (tone, target) in zip(tones, targets) {
            #expect(abs(tone.h - target.0) < 1)
            #expect(abs(tone.l - target.1) < 0.01)
            #expect(tone.s >= 0.94)
        }
    }

    @Test func readingFieldUsesADistinctSecondInkBeforeAnAccent() {
        let cyan = Hsl(h: 187, s: 0.9, l: 0.3).toArgb()
        let gold = Hsl(h: 45, s: 0.9, l: 0.5).toArgb()
        let pink = Hsl(h: 315, s: 0.9, l: 0.6).toArgb()
        let jacket = AppCoverSwatches(ambient: cyan, ambientSecond: gold, accent: pink)
        let tones = LoopLight.tones(jacket, fallback: AppRGBA(argb: -1))
        #expect(abs(Hsl.of(tones[0].toArgb()).h - 187) < 1)
        #expect(abs(Hsl.of(tones[1].toArgb()).h - 45) < 1)
    }

    @Test func readingFieldUsesCoverHueAndKeepsContrast() {
        let fallback = AppRGBA(argb: -1)
        for hue in stride(from: 0, to: 360, by: 10) {
            let paint = Hsl(h: Float(hue), s: 0.9, l: 0.5).toArgb()
            let palette = AppCoverSwatches(ambient: paint, ambientSecond: -1, accent: nil)
            let tones = LoopLight.tones(palette, fallback: fallback)
            let diff = abs(Hsl.of(tones[0].toArgb()).h - Float(hue))
            #expect(min(diff, 360 - diff) < 2)
            for tone in tones {
                #expect(contrastRatio(tone.toArgb(), Int32(bitPattern: 0xff141213)) >= 5.5)
            }
        }
    }

    @Test func ambientOnlyWhenVisibleAndAllowed() {
        for mask in 0..<16 {
            let active = LoopAmbientField.canAnimate(visible: mask & 1 != 0, active: mask & 2 != 0,
                                                     reduced: mask & 4 != 0, contrast: mask & 8 != 0)
            #expect(active == (mask == 3))
        }
    }
}
