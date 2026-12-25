import SwiftUI

/// Journal panels use fixed sRGB colours across themes, like book jackets.
extension LoopLight {
  public struct Panel: Equatable, Sendable {
    public let fade, shine, accent, ground: Color

    private init(_ fade: UInt32, _ shine: UInt32, _ accent: UInt32, ground: UInt32 = 0x171822) {
        self.fade = LoopColors.rgb(fade)
        self.shine = LoopColors.rgb(shine)
        self.accent = LoopColors.rgb(accent)
        self.ground = LoopColors.rgb(ground)
    }

    public static let time = Panel(0x131555, 0x8A3DFF, 0xFFFFFF)
    public static let timeByMonth = Panel(0x131555, 0x8A3DFF, 0x49F9FF)
    public static let days = Panel(0x12333F, 0x077C80, 0x72F9E1)
    public static let pages = Panel(0x421533, 0xF84985, 0xFF9BD0)
    public static let ratings = Panel(0x481001, 0xFD430A, 0xFFE100, ground: 0x281014)
    public static let finished = Panel(0x602227, 0xEB6B32, 0xFFD5A7)
    public static let books = Panel(0x142653, 0x415CF6, 0xADCAFF)
    public static let mostRead = Panel(0x0D4540, 0x1CA372, 0x72F9E1)
    public static let all = [time, timeByMonth, days, pages, ratings, finished, books, mostRead]

    public static let shineAlpha = 0.42
    public static let ink = Color.white
    public static let quietInk = ink.opacity(0.82)
    // Final alpha. Multiplying quiet ink by 0.7 loses contrast over the pages glow.
    public static let futureInk = ink.opacity(0.7)
    public static let hourBase = LoopColors.rgb(0x008DFF)
    public static let hourTop = LoopColors.rgb(0x49F9FF)
    public static let peak = LoopColors.rgb(0xFFCC19)
    public static let ratingBar = LoopColors.rgb(0xFF6A1F)
    public static let finishedDay = LoopColors.rgb(0xFFCB95)
    public static let onFinishedDay = LoopColors.rgb(0x3A2322)
    public static let bookLines = [0x72F9E1, 0xFFC785, 0xFF9BD0, 0x9DB6FF, 0xD89EFC].map(LoopColors.rgb)

    public static func bookLine(_ index: Int) -> Color {
        guard !bookLines.isEmpty else { return books.accent }
        let offset = index % bookLines.count
        return bookLines.indices.contains(offset) ? bookLines[offset] : books.accent
    }

    public static func day(_ share: Double) -> (Color, Color) {
        let part = min(1, max(0, share))
        if part <= 0.5 {
            return (LoopColors.rgb(0x1C6A6C).mix(with: LoopColors.rgb(0x1E8081), by: part * 2, in: .device), ink)
        }
        return (LoopColors.rgb(0x43B9AC).mix(with: days.accent, by: part * 2 - 1, in: .device),
                LoopColors.rgb(0x04262B))
    }

    public static func dot(_ share: Double) -> Color {
        LoopColors.rgb(0x23817F).mix(with: days.accent, by: sqrt(min(1, max(0, share))), in: .device)
    }

    func colors(over base: LoopColors) -> LoopColors {
        let plain = base.highContrast
        let track = Self.ink.opacity(0.16)
        return LoopColors(
            background: plain ? base.background : ground, onBackground: plain ? base.onBackground : Self.ink,
            raised: plain ? base.raised : fade, muted: plain ? base.muted : Self.quietInk,
            primary: plain ? base.primary : accent, onPrimary: plain ? base.onPrimary : ground,
            action: plain ? base.action : accent, onAction: plain ? base.onAction : ground,
            positive: plain ? base.positive : accent, highlight: plain ? base.spot : Self.peak,
            alert: base.alert, danger: base.danger, surfaceContainerHigh: plain ? base.surfaceContainerHigh : track,
            surfaceContainer: plain ? base.surfaceContainer : track, spot: base.spot, highContrast: plain)
    }
}
}
