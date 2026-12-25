import SwiftUI

public enum AppStatusTone: Sendable { case good, neutral, problem }
public struct AppStatusPill: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.appTypeScale) private var scale
    let label: String; let tone: AppStatusTone
    let collapsible: Bool
    let ink: Color?
    public init(_ label: String, tone: AppStatusTone, collapsible: Bool = false, ink: Color? = nil) {
        self.label = label; self.tone = tone; self.collapsible = collapsible; self.ink = ink
    }
    public var body: some View {
        if collapsible {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppLayout.headingGap) {
                    AppStatusDot(tone: tone, color: ink)
                    Text(label).loopText(LoopRecoveryLayout.status).lineLimit(1).foregroundStyle(ink ?? loop.action)
                }.fixedSize()
                AppStatusDot(tone: tone, color: ink)
            }.accessibilityElement(children: .ignore).accessibilityLabel(label)
        } else { words }
    }
    private var words: some View {
        HStack(spacing: AppLayout.headingGap) {
            AppStatusDot(tone: tone, color: ink)
            Text(label).appTextStyle(DesignTokens.Typography.button)
                .foregroundStyle(tone == .problem ? loop.alert : theme.colors[tone == .good ? .onSurface : .onSurfaceVariant].color)
        }.lineLimit(scale > 1 ? nil : 1).frame(minHeight: AppLayout.statusHeight).accessibilityElement(children: .combine)
    }
}
public struct AppStatusDot: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    let tone: AppStatusTone
    let color: Color?
    public init(tone: AppStatusTone, color: Color? = nil) { self.tone = tone; self.color = color }
    public var body: some View {
        Group {
            if tone == .neutral { Circle().strokeBorder(color ?? theme.colors[.outline].color, lineWidth: AppLayout.statusRingWidth) }
            else { Circle().fill(color ?? (tone == .good ? loop.positive : loop.alert)) }
        }.frame(width: AppLayout.headingGap, height: AppLayout.headingGap).accessibilityHidden(true)
    }
}
#Preview { KitPreview { AppStatusPill("Connected", tone: .good); AppStatusPill("Checking", tone: .neutral); AppStatusPill("Sign-in needed", tone: .problem) } }
