import SwiftUI
import Testing
@testable import YabaiUI

struct LoopLightTest {
    typealias Light = LoopLight.Panel

    private func over(_ foreground: Color, _ background: Color) -> Color {
        let env = EnvironmentValues()
        let front = foreground.resolve(in: env)
        let back = background.resolve(in: env)
        func channel(_ a: Float, _ b: Float) -> Double {
            Double(a * front.opacity + b * (1 - front.opacity))
        }
        return Color(.sRGB, red: channel(front.red, back.red), green: channel(front.green, back.green),
                     blue: channel(front.blue, back.blue))
    }

    private func luminance(_ color: Color) -> Double {
        let c = color.resolve(in: EnvironmentValues())
        return 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
    }

    private func contrast(_ first: Color, _ second: Color) -> Double {
        let a = luminance(first) + 0.05, b = luminance(second) + 0.05
        return max(a, b) / min(a, b)
    }

    @Test func textStaysReadableOnTheBrightestSpotOfEveryPanel() {
        for light in Light.all {
            for base in [light.ground, light.fade] {
                for surface in [base, over(light.shine.opacity(Light.shineAlpha), base)] {
                    #expect(contrast(surface, Light.ink) >= 4.5)
                    #expect(contrast(surface, over(Light.quietInk, surface)) >= 4.5)
                    #expect(contrast(surface, light.accent) >= 3)
                }
            }
        }
    }

    @Test func futurePagesLabelsKeepContrastAtFullShine() {
        let pages = Light.pages
        for base in [pages.ground, pages.fade] {
            let surface = over(pages.shine.opacity(Light.shineAlpha), base)
            let ink = Light.futureInk
            #expect(contrast(surface, over(ink, surface)) >= 4.5)
        }
    }

    @Test func calendarSlotsMeetWithoutChangingThePaintedDay() {
        let gap = AppJournalCalendarDefaults.monthGap
        for phone: CGFloat in [375, 393] {
            let inner = phone - 2 * (appGutter() + AppLayout.inset)
            let slot = AppJournalCalendarDefaults.slotSize(rowWidth: inner + gap)
            #expect(slot.width >= 44 && slot.height == slot.width)
            #expect(abs(slot.width * 7 - (inner + gap)) < 0.001)
            #expect(abs(slot.width - gap - (inner - 6 * gap) / 7) < 0.001)
        }
    }

    @Test func everyDayOfTheCalendarIsReadable() {
        let lit = over(Light.days.shine.opacity(Light.shineAlpha), Light.days.fade)
        #expect(luminance(Light.day(0).0) > luminance(lit))
        #expect(luminance(Light.dot(0)) > luminance(lit))
        var previous = 0.0
        for step in 0...100 {
            let (square, ink) = Light.day(Double(step) / 100)
            #expect(contrast(square, ink) >= 4.5)
            #expect(luminance(square) >= previous)
            previous = luminance(square)
        }
        #expect(contrast(Light.finishedDay, Light.onFinishedDay) >= 4.5)
    }

    @Test func bookLinesAndTheirTimesReadOnTheBooksPanel() {
        let lit = over(Light.books.shine.opacity(Light.shineAlpha), Light.books.fade)
        for line in Light.bookLines { #expect(contrast(lit, line) >= 4.5) }
    }

    @MainActor @Test func waitingHoursFollowTheSameDayAcrossBothEmptyStates() {
        #expect(AppJournalWaitingHours.shares == [
            0.16, 0.08, 0.04, 0.04, 0.04, 0.04, 0.08, 0.20, 0.28, 0.16, 0.08, 0.08,
            0.20, 0.24, 0.12, 0.08, 0.12, 0.24, 0.36, 0.56, 0.80, 1, 0.72, 0.36,
        ])
    }

    @Test func highContrastUsesTheThemeAndSpot() throws {
        let plain = try #require(LoopColors.palettes[.highContrast])
        let paper = try #require(LoopColors.palettes[.paper])
        for light in Light.all {
            let colors = light.colors(over: plain)
            #expect(colors.highlight == plain.spot)
            #expect(colors.raised == plain.raised)
            #expect(colors.action == plain.action)
            let lit = light.colors(over: paper)
            #expect(lit.onBackground == Light.ink)
            #expect(lit.action == light.accent && lit.positive == light.accent)
            #expect(lit.highlight == Light.peak)
        }
    }
}
