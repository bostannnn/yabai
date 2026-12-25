import CoreModel
import Foundation
import SwiftUI
import YabaiUI

struct JournalAurora: View {
    @State private var selectedHour: Int?
    @State private var direction = AppScrubDirection.undecided
    @State private var plotWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    let hours: [JournalTimeBucket]
    let pace: String?
    var body: some View {
        if let peak = hours.max(by: { $0.totalMillis < $1.totalMillis }), peak.totalMillis > 0 {
            let chosen = hours.first { $0.key == selectedHour } ?? peak
            let total = journalOverviewDuration(hours.reduce(Int64.zero) { $0 + $1.totalMillis })
            AppJournalPanel(.time) { ink in
                Text("Reading time").journalText(AppJournalTypography.label).accessibilityAddTraits(.isHeader)
                let stacked = large || total.count > 12
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
                    : AnyLayout(HStackLayout(spacing: AppLayout.gridGap))
                layout {
                    if large {
                        Text(total).journalText(AppMaterialTypography.headlineLarge)
                    } else {
                        Text(AppJournalTypography.total(total)).lineLimit(1).minimumScaleFactor(0.6)
                            .accessibilityLabel(total).layoutPriority(1)
                    }
                    if let pace {
                        Text(pace).journalText(AppMaterialTypography.bodySmall).foregroundStyle(ink.muted)
                            .multilineTextAlignment(stacked ? .leading : .trailing)
                            .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
                    }
                }
                VStack(spacing: AppLayout.headingGap) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            Text("By hour").journalText(AppJournalTypography.label).fixedSize()
                            Spacer()
                            detailsLink.fixedSize()
                        }
                        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
                            Text("By hour").journalText(AppJournalTypography.label)
                            detailsLink
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    hourlyPlot(peak: peak, chosen: chosen, ink: ink)
                    Rectangle().fill(ink.hair).frame(height: AppLayout.hairline)
                    JournalValueRow(label: chosen.hourLabel(peak: peak.key),
                                    value: journalOverviewDuration(chosen.totalMillis))
                        .accessibilityHidden(true)
                }.padding(.top, AppLayout.headingGap)
            }
            .journalBreakdown(isPresented: $details, title: "By hour") {
                JournalBreakdown(hours.map { JournalValue(label: $0.hourRange, amount: $0.totalMillis) })
            }
            .onChange(of: hours) { _, _ in selectedHour = nil }
        }
    }

    @State private var details = false
    @ScaledMetric private var scale: CGFloat = 1
    private var large: Bool { typeSize.isAccessibilitySize || scale > 1.25 }

    private var detailsLink: some View {
        JournalLink(text: "Details", label: "Details, By hour") { details = true }
    }

    private func select(at x: CGFloat) {
        if let index = journalHourIndex(x: x, width: plotWidth, count: hours.count) {
            selectedHour = hours[index].key
        }
    }

    private func hourlyPlot(peak: JournalTimeBucket, chosen: JournalTimeBucket, ink: LoopColors) -> some View {
        let selected = chosen.key
        let axis = journalHourScale(peak.totalMillis)
        let ticks = axis.ticks
        return HStack(alignment: .top, spacing: AppLayout.headingGap) {
            if !ticks.isEmpty && !large {
                VStack(alignment: .trailing, spacing: .zero) {
                    ForEach(ticks, id: \.self) { tick in
                        Text(tick).appTextStyle(DesignTokens.Typography.labelSmall).monospacedDigit()
                        if tick != "0" { Spacer(minLength: .zero) }
                    }
                }.frame(height: AppJournalMetrics.hours).foregroundStyle(ink.muted).accessibilityHidden(true)
            }
            VStack(spacing: AppLayout.headingGap) {
                AppJournalBarChart(values: hours.map { Double($0.totalMillis) },
                    highlighted: hours.map { $0.key == selected },
                    gap: AppLayout.smallGap, description: journalReadingHoursLabel(hours), hourly: true, top: Double(axis.top))
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plotWidth = $0 }
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("journal-hour-chart")
                    .modifier(AppHorizontalScrub(began: { _ in direction = .undecided }, moved: { origin, location in
                        direction = direction.after(from: origin, to: location, touchSlop: AppLayout.actionGap)
                        if direction == .horizontal { select(at: location.x) }
                        return direction
                    }, ended: { location in
                        if direction == .undecided { select(at: location.x) }
                    }, cancelled: { direction = .undecided }))
                    .accessibilityValue(chosen.spokenHour(peak: peak.key))
                    .accessibilityAdjustableAction { direction in
                        selectedHour = chosen.adjustedHour(direction, in: hours)?.key
                    }
                    .background {
                        Canvas { context, size in
                            var guides = Path()
                            for y in [CGFloat.zero, size.height / 2, size.height] {
                                guides.move(to: CGPoint(x: 0, y: y))
                                guides.addLine(to: CGPoint(x: size.width, y: y))
                            }
                            context.stroke(guides, with: .color(ink.hair),
                                style: StrokeStyle(lineWidth: AppLayout.hairline,
                                                   dash: [AppLayout.smallGap, AppLayout.tinyGap]))
                        }
                    }
                HStack(spacing: .zero) {
                    ForEach(large ? [0, 12, 24] : [0, 6, 12, 18, 24], id: \.self) { hour in
                        if hour != 0 { Spacer(minLength: .zero) }
                        Text(String(format: "%02d:00", hour)).appTextStyle(DesignTokens.Typography.labelSmall)
                            .monospacedDigit()
                    }
                }.foregroundStyle(ink.muted).accessibilityHidden(true)
            }
        }.fixedSize(horizontal: false, vertical: true)
    }

}

extension JournalTimeBucket {
    func hourLabel(peak: Int) -> String { (key == peak ? "Peak · " : "") + hourRange }
    func spokenHour(peak: Int) -> String { hourLabel(peak: peak) + ", " + journalOverviewDuration(totalMillis) }

    func adjustedHour(_ direction: AccessibilityAdjustmentDirection, in hours: [JournalTimeBucket]) -> JournalTimeBucket? {
        guard let index = hours.firstIndex(where: { $0.key == key }) else { return nil }
        switch direction {
        case .increment: return hours[min(index + 1, hours.count - 1)]
        case .decrement: return hours[max(index - 1, 0)]
        @unknown default: return self
        }
    }

    var hourRange: String { String(format: "%02d:00–%02d:00", key, key + 1) }
}

func journalHourIndex(x: CGFloat, width: CGFloat, count: Int) -> Int? {
    guard x.isFinite, width.isFinite, width > 0, count > 0 else { return nil }
    let fraction = max(0, min(x, width)) / width
    return min(count - 1, Int(fraction * CGFloat(count)))
}

struct JournalHourScale: Hashable, Sendable {
    let top: Int64
    let ticks: [String]
}

private let hourSteps: [Int64] = [5, 10, 15, 30, 60, 120, 300, 600, 900, 1800,
    3600, 7200, 10800, 18000, 36000, 54000, 72000, 108000, 180000].map { $0 * 1000 }

func journalHourScale(_ peak: Int64) -> JournalHourScale {
    guard peak >= 1000 else { return JournalHourScale(top: max(peak, 1), ticks: []) }
    let hundred: Int64 = 360_000_000
    let step = hourSteps.first { $0 * 2 >= peak } ?? ((peak / 2 + hundred - 1) / hundred * hundred)
    func span(_ ms: Int64) -> String {
        if ms % 3_600_000 == 0 { return "\(ms / 3_600_000)h" }
        if ms % 60_000 == 0 { return "\(ms / 60_000)m" }
        return "\(ms / 1000)s"
    }
    let top = step > Int64.max / 2 ? Int64.max : step * 2
    return .init(top: top, ticks: [span(top), span(step), "0"])
}

func journalOverviewDuration(_ millis: Int64) -> String {
    if millis <= 0 { return "0 sec" }
    if millis < 1_000 { return "<1 sec" }
    if millis < 60_000 { return "\(millis / 1_000) sec" }
    return formatJournalMinutes(millis).replacingOccurrences(of: " 0 min", with: "", options: .literal)
}

struct JournalBreakdownPresented: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    func journalBreakdown(isPresented: Binding<Bool>, title: String, rows: @escaping () -> JournalBreakdown) -> some View {
        modifier(JournalDetails(details: isPresented, title: title, rows: rows))
    }
}

/// Attached outside the panel's colour scope. Open a day only after dismissal.
private struct JournalDetails: ViewModifier {
    @Binding var details: Bool
    let title: String
    let rows: () -> JournalBreakdown
    @State private var pending: (() -> Void)?

    func body(content: Content) -> some View {
        content.preference(key: JournalBreakdownPresented.self, value: details)
            .modifier(AppSideSheet(isPresented: $details, title: title, onDismiss: {
                let action = pending
                pending = nil
                action?()
            }, loop: true) {
                JournalBreakdownRows(data: rows()) { action in
                    pending = action
                    details = false
                }
            })
    }
}

private struct JournalValueRow: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.journalColors) private var colors
    let label: String
    let value: String
    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
            : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
        layout {
            HStack(spacing: AppLayout.headingGap) {
                RoundedRectangle(cornerRadius: AppLayout.tinyGap)
                    .fill(colors.highlight)
                    .frame(width: AppLayout.headingGap, height: AppLayout.headingGap)
                    .accessibilityHidden(true)
                Text(label).journalText(AppMaterialTypography.bodyMedium)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Text(value).monospacedDigit().journalText(LoopType.action).foregroundStyle(colors.highlight)
        }.accessibilityElement(children: .combine)
    }
}
