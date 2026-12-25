import CryptoKit
import Foundation
import Testing
@testable import YabaiUI

struct DesignTokensTests {
    @Test func sourceProvenanceMatchesIncludingUsageAndSchema() throws {
        let digest = SHA256.hash(data: try TokenSource.data()).map { String(format: "%02x", $0) }.joined()
        #expect(DesignTokens.sourceSHA256 == digest, Comment(rawValue: regenerationHint))
    }

    @Test func themesAndEveryColorMatchSourceInOrder() throws {
        let source = try TokenSource.read()
        #expect(DesignTokens.themes.map(\.id.rawValue) == source.color.themes.map(\.id), Comment(rawValue: regenerationHint))
        #expect(AppThemeID.allCases.map(\.rawValue) == source.color.themes.map(\.id), Comment(rawValue: regenerationHint))
        #expect(DesignTokens.colorTokenNames == source.color.tokens.map(\.name), Comment(rawValue: regenerationHint))
        let colors = source.color.tokens.filter { $0.name != "ground-pattern" }
        #expect(AppColorToken.allCases.map(\.rawValue) == colors.map(\.name), Comment(rawValue: regenerationHint))
        for (theme, expected) in zip(DesignTokens.themes, source.color.themes) {
            #expect(theme.name == expected.name, Comment(rawValue: regenerationHint))
            #expect(theme.kind.rawValue == expected.kind, Comment(rawValue: regenerationHint))
            #expect(theme.colors.all.map(\.name) == colors.map(\.name), Comment(rawValue: regenerationHint))
            for token in source.color.tokens {
                if case let .themes(values) = token.value {
                    #expect(Set(values.keys) == Set(source.color.themes.map(\.id)), Comment(rawValue: regenerationHint))
                }
                let value = try token.value.value(for: expected.id)
                if token.name == "ground-pattern" {
                    #expect(theme.groundPattern == (try sourcePattern(value)), Comment(rawValue: regenerationHint))
                } else {
                    let actual = try #require(theme.colors.all.first { $0.name == token.name }, Comment(rawValue: regenerationHint))
                    let expectedColor = try sourceColor(value, theme: theme)
                    expectColor(actual.value, expectedColor, context: "\(theme.id.rawValue)/\(token.name)")
                    let id = try #require(AppColorToken(rawValue: token.name), Comment(rawValue: regenerationHint))
                    #expect(theme.colors[id] == actual.value, Comment(rawValue: regenerationHint))
                }
            }
        }
    }

    @Test func spacingAndRadiusMatchSourceInOrder() throws {
        let source = try TokenSource.read()
        for (actual, expected) in [(DesignTokens.Spacing.all, source.spacing.tokens),
                                   (DesignTokens.Radius.all, source.radius.tokens)] {
            #expect(actual.map(\.name) == expected.map(\.name), Comment(rawValue: regenerationHint))
            for (token, sourceToken) in zip(actual, expected) {
                #expect(token.value == (try scalar(sourceToken.value, suffix: "px")), Comment(rawValue: regenerationHint))
            }
        }
    }

    @Test func typographyMatchesSourceInOrder() throws {
        let source = try TokenSource.read().type
        #expect(Set(AppFontFamily.allCases.map(\.rawValue)) == Set(source.families.keys), Comment(rawValue: regenerationHint))
        for family in AppFontFamily.allCases {
            #expect(family.cssStack == source.families[family.rawValue], Comment(rawValue: regenerationHint))
        }
        #expect(DesignTokens.fontFaces.count == source.fonts.count, Comment(rawValue: regenerationHint))
        for (actual, expected) in zip(DesignTokens.fontFaces, source.fonts) {
            #expect(actual.family == expected.family, Comment(rawValue: regenerationHint))
            #expect(actual.file == expected.file, Comment(rawValue: regenerationHint))
            #expect("\(actual.weight.lowerBound) \(actual.weight.upperBound)" == expected.weight, Comment(rawValue: regenerationHint))
            #expect(actual.style == expected.style, Comment(rawValue: regenerationHint))
        }
        let styles = source.groups.flatMap { group in group.styles.map { (group, $0) } }
        #expect(DesignTokens.Typography.all.map(\.name) == styles.map { $0.1.name }, Comment(rawValue: regenerationHint))
        for (actual, (group, expected)) in zip(DesignTokens.Typography.all, styles) {
            #expect(actual.value.group == group.name, Comment(rawValue: regenerationHint))
            #expect(actual.value.family.rawValue == group.family, Comment(rawValue: regenerationHint))
            #expect(actual.value.size == (try scalar(expected.fontSize, suffix: "px")), Comment(rawValue: regenerationHint))
            #expect(actual.value.lineHeight == (try scalar(expected.lineHeight, suffix: "px")), Comment(rawValue: regenerationHint))
            #expect(actual.value.weight == expected.fontWeight, Comment(rawValue: regenerationHint))
            let tracking = try expected.letterSpacing.map { try scalar($0, suffix: "em") }
            #expect(actual.value.letterSpacingEm == tracking, Comment(rawValue: regenerationHint))
        }
    }

    @Test func spotValues() {
        #expect(DesignTokens.themes.count == 11)
        #expect(DesignTokens.graphite.colors.background == AppRGBA(red: 16.0 / 255, green: 18.0 / 255, blue: 20.0 / 255, alpha: 1))
        #expect(DesignTokens.paper.colors.surfaceSelected == DesignTokens.paper.colors.primaryContainer)
        #expect(DesignTokens.blueprint.colors.barEdge.alpha == 0.35)
        #expect(DesignTokens.Radius.radiusPill == 999)
        #expect(DesignTokens.Typography.displayTitle.letterSpacingEm == -0.05)
        #expect(DesignTokens.Typography.bodyLarge.letterSpacingEm == -0.018)
        #expect(DesignTokens.Spacing.gutterCompact == 16)
        #expect(DesignTokens.blueprint.groundPattern == .grid(
            spacing: 24, lineWidth: 1,
            color: AppRGBA(red: 155.0 / 255, green: 231.0 / 255, blue: 1, alpha: 0.08)
        ))
        #expect(DesignTokens.detective.groundPattern == .grain(
            speckSize: 0.5...0.8, tile: 20,
            color: AppRGBA(red: 92.0 / 255, green: 62.0 / 255, blue: 20.0 / 255, alpha: 0.13)
        ))
        #expect(DesignTokens.terminal95.groundPattern == .dots(
            spacing: 16, radius: 1,
            color: AppRGBA(red: 124.0 / 255, green: 1, blue: 138.0 / 255, alpha: 0.11)
        ))
        #expect(DesignTokens.vhsNight.groundPattern == .scanlines(
            spacing: 2, lineWidth: 1, color: AppRGBA(red: 1, green: 1, blue: 1, alpha: 0.04)
        ))
        #expect(DesignTokens.crimsonCourt.groundPattern == AppGroundPattern.none)
    }
}

private func expectColor(_ actual: AppRGBA, _ expected: AppRGBA, context: String) {
    let message = Comment(rawValue: "\(context): \(regenerationHint)")
    #expect(abs(actual.red - expected.red) < 1e-12, message)
    #expect(abs(actual.green - expected.green) < 1e-12, message)
    #expect(abs(actual.blue - expected.blue) < 1e-12, message)
    #expect(abs(actual.alpha - expected.alpha) < 1e-12, message)
}

/// Interpret the JSON directly; aliases refer to the named generated colour in this same theme.
/// Every referent is itself checked against its source in themesAndEveryColorMatchSourceInOrder.
private func sourceColor(_ text: String, theme: AppTheme) throws -> AppRGBA {
    if let alias = try captures(#"\{([^}]+)\}(?: at ([0-9.]+)%)?"#, in: text) {
        let target = try #require(theme.colors.all.first { $0.name == alias[0] }, Comment(rawValue: regenerationHint)).value
        let multiplier = alias[1].isEmpty ? 1 : try scalar(alias[1] + "%", suffix: "%") / 100
        return AppRGBA(red: target.red, green: target.green, blue: target.blue, alpha: target.alpha * Double(multiplier))
    }
    if let rgba = try captures(#"rgba\(\s*([0-9.]+)\s*,\s*([0-9.]+)\s*,\s*([0-9.]+)\s*,\s*([0-9.]+)\s*\)"#, in: text) {
        let numbers = try rgba.map { value -> Double in
            guard let number = Double(value) else { throw SourceError("Bad rgba \(text)") }
            return number
        }
        return AppRGBA(red: numbers[0] / 255, green: numbers[1] / 255, blue: numbers[2] / 255, alpha: numbers[3])
    }
    return try hexColor(text)
}

private func hexColor(_ text: String, opacity: Double = 1) throws -> AppRGBA {
    guard text.first == "#", [7, 9].contains(text.utf8.count), let hex = UInt64(text.dropFirst(), radix: 16) else {
        throw SourceError("Unknown hex colour \(text)")
    }
    let rgb = text.count == 9 ? hex >> 8 : hex
    let alpha = text.count == 9 ? Double(hex & 255) / 255 : 1
    return AppRGBA(red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
                   blue: Double(rgb & 255) / 255, alpha: alpha * opacity)
}

private func sourcePattern(_ text: String) throws -> AppGroundPattern {
    if text == "none" { return .none }
    let parts = text.components(separatedBy: ", ")
    guard parts.count == 3 else { throw SourceError("Unknown pattern \(text)") }
    let colorParts = parts[2].components(separatedBy: " at ")
    guard colorParts.count == 2 else { throw SourceError("Missing pattern opacity \(text)") }
    let color = try hexColor(colorParts[0], opacity: Double(scalar(colorParts[1], suffix: "%")) / 100)
    if let grid = try captures(#"grid ([0-9.]+)"#, in: parts[0]),
       let width = try captures(#"([0-9.]+)px lines"#, in: parts[1]) {
        return .grid(spacing: try scalar(grid[0] + "px", suffix: "px"),
                     lineWidth: try scalar(width[0] + "px", suffix: "px"), color: color)
    }
    if let dots = try captures(#"dots ([0-9.]+)"#, in: parts[0]),
       let radius = try captures(#"([0-9.]+) radius"#, in: parts[1]) {
        return .dots(spacing: try scalar(dots[0] + "px", suffix: "px"),
                     radius: try scalar(radius[0] + "px", suffix: "px"), color: color)
    }
    if let lines = try captures(#"scanlines ([0-9.]+)"#, in: parts[0]),
       let width = try captures(#"([0-9.]+)px lines"#, in: parts[1]) {
        return .scanlines(spacing: try scalar(lines[0] + "px", suffix: "px"),
                          lineWidth: try scalar(width[0] + "px", suffix: "px"), color: color)
    }
    if parts[0] == "grain",
       let grain = try captures(#"specks ([0-9.]+)-([0-9.]+) in a ([0-9.]+) tile"#, in: parts[1]) {
        let low = try scalar(grain[0] + "px", suffix: "px")
        let high = try scalar(grain[1] + "px", suffix: "px")
        guard low <= high else { throw SourceError("Reversed speck range \(text)") }
        return .grain(speckSize: low...high, tile: try scalar(grain[2] + "px", suffix: "px"), color: color)
    }
    throw SourceError("Unknown pattern \(text)")
}
