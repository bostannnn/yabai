import SwiftUI
import Testing
@testable import YabaiUI

struct LoopCoverTonesTest {
    private struct Fixture: Decodable {
        let functions: [String: [Sample]]
        struct Sample: Decodable {
            let name: String
            let input: Input
            let output: Output
            struct Input: Decodable {
                let cover: Cover?
                struct Cover: Decodable {
                    let ambient, ambientSecond: Int32
                    let accent: Int32?
                }
            }
            struct Output: Decodable { let deep, glow, night: Int32 }
            var tones: LoopCoverTones {
                loopCoverTones(input.cover.map {
                    AppCoverSwatches(ambient: $0.ambient, ambientSecond: $0.ambientSecond, accent: $0.accent)
                })
            }
        }
    }

    private func samples() throws -> [Fixture.Sample] {
        let url = try #require(Bundle.module.url(forResource: "LoopCoverTones", withExtension: "json"))
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        let rows = try #require(fixture.functions["loopCoverTones"])
        try #require(rows.count == 421)
        return rows
    }

    @Test func theFixtureForTheIPhoneHoldsTheseTones() throws {
        var changed = 0, channels = 0
        for row in try samples() {
            let tones = row.tones
            let before = channels
            for (colour, reference) in [(tones.deep, row.output.deep), (tones.glow, row.output.glow), (tones.night, row.output.night)] {
                for shift in [0, 8, 16, 24] {
                    let difference = abs(((colour.toArgb() >> shift) & 255) - ((reference >> shift) & 255))
                    if difference != 0 { channels += 1 }
                    #expect(difference <= 1, "\(row.name) at shift \(shift)")
                }
            }
            if channels != before { changed += 1 }
        }
        print("LoopCoverTones: \(changed) of 421 covers differ, \(channels) channels")
    }

    @Test func whiteTextReadsOnEveryToneOfEveryCover() throws {
        for row in try samples() {
            let tones = row.tones
            for (ground, minimum) in [(tones.deep, 8.0), (tones.glow, 5.8), (tones.night, 8.0)] {
                #expect(contrastRatio(-1, ground.toArgb()) >= minimum, "\(row.name)")
                let second = ground.coverMix(AppRGBA(argb: -1), (secondInkAlpha * 255).rounded() / 255)
                #expect(contrastRatio(second.toArgb(), ground.toArgb()) >= 4.5, "\(row.name)")
            }
        }
    }

    @Test func textStaysReadableWhileOneCoversColourTurnsIntoAnothers() {
        let others = [Float(0), 47, 60, 120, 240, 300].map { loopCoverTonesOf(hue: $0) } + [loopCoverTones(nil)]
        for hue in stride(from: 0, to: 360, by: 5) {
            for other in others {
                let between = loopCoverTonesOf(hue: Float(hue)).mixedWith(other, share: 0.5)
                #expect(contrastRatio(-1, between.deep.toArgb()) >= 8 - 0.05)
                #expect(contrastRatio(-1, between.glow.toArgb()) >= 5.8 - 0.05)
            }
        }
    }

    @Test func aCoverKeepsItsHueAndOneWithoutColourIsANeutralSlate() throws {
        let rows = try samples()
        func tones(_ name: String) throws -> LoopCoverTones {
            try #require(rows.first { $0.name == name }).tones
        }
        let slate = loopCoverTones(nil)
        for name in ["grey", "black", "white", "black-and-white", "cream"] {
            #expect(try tones(name) == slate)
        }
        #expect(Hsl.of(slate.deep.toArgb()).s < 0.2)
        let expected: [(String, Float)] = [
            ("dark-hue-210", Hsl.of(loopCoverTonesOf(hue: 210).deep.toArgb()).h),
            ("quiet-second-colour", 211), ("hue-120", 120), ("green-with-berries", 162),
            ("quiet-navy-with-berries", 212), ("dark-sage", 103), ("navy-with-a-sun", 13),
            ("moon-over-lavender", 235), ("cream-with-a-bird", 8), ("hue-55", 43)
        ]
        for (name, hue) in expected {
            let actual = try Hsl.of(tones(name).deep.toArgb())
            #expect(abs(actual.h - hue) <= 3, "\(name)")
        }
        let quiet = try Hsl.of(tones("quiet-hue-120").deep.toArgb())
        let vivid = try Hsl.of(tones("hue-120").deep.toArgb())
        #expect(abs(vivid.h - quiet.h) <= 3)
        #expect(quiet.s < vivid.s - 0.1)
    }

    @Test func coverInkInEveryTheme() {
        for (_, colours) in LoopColors.palettes {
            #expect(colours.coverInk == (colours.highContrast ? colours.onBackground : Color.white))
            if colours.highContrast {
                #expect(colours.coverSecondInk == colours.onBackground)
            } else {
                #expect(abs(colours.coverSecondInk.resolve(in: EnvironmentValues()).opacity - 0.86) < 0.001)
            }
        }
    }
}
