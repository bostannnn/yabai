import CoreModel
import Foundation
import SwiftUI
import YabaiUI

struct JournalAurora: View {
    @Environment(\.loopColors) private var colors
    let hours: [JournalTimeBucket]
    let pace: String?
    var body: some View {
        if let peak = hours.max(by: { $0.totalMillis < $1.totalMillis }), peak.totalMillis > 0 {
            let total = formatJournalReadingTime(hours.reduce(Int64.zero) { $0 + $1.totalMillis })
            AppPanel {
                VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                    Text("Reading time").loopText(LoopType.action).accessibilityAddTraits(.isHeader)
                    Text(total).loopText(LoopReadingLayout.title).foregroundStyle(colors.action).monospacedDigit()
                    if let pace { Text(pace).loopText(LoopType.caption) }
                    HStack {
                        Text("By hour").loopText(LoopType.action)
                        Spacer()
                        JournalDetailsButton(title: "By hour", subtitle: total) {
                            hours.map { ($0.hourRange, exactJournalTime($0.totalMillis)) }
                        }
                    }
                    AppJournalBarChart(values: hours.map { Double($0.totalMillis) },
                        labels: hours.map { $0.key % 6 == 0 ? $0.label : nil },
                        highlighted: hours.map { $0.key == peak.key }, highlightColor: .tertiary,
                        gap: AppLayout.smallGap, description: journalReadingHoursLabel(hours))
                    JournalValueRow(label: "Peak · \(peak.hourRange)", value: formatJournalReadingTime(peak.totalMillis))
                }.padding(AppLayout.inset).foregroundStyle(colors.onBackground)
                    .background {
                        if !colors.highContrast {
                            LinearGradient(colors: [colors.action.opacity(0.16), colors.wash, colors.positive.opacity(0.12)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        }
                    }
            }
        }
    }
}

private extension JournalTimeBucket {
    var hourRange: String { String(format: "%02d:00–%02d:00", key, (key + 1) % 24) }
}

func exactJournalTime(_ millis: Int64) -> String {
    let seconds = millis / 1000
    return String(format: "%lld:%02lld:%02lld", seconds / 3600, seconds / 60 % 60, seconds % 60)
}

struct JournalChartPanel: View {
    let chart: JournalChartData
    let rows: () -> [(String, String)]
    var body: some View {
        AppPanel {
            VStack(alignment: .leading, spacing: AppLayout.gridGap) {
                HStack {
                    JournalSectionHeader(title: chart.title, summary: chart.summary)
                    JournalDetailsButton(title: chart.title, subtitle: chart.summary, rows: rows)
                }
                AppJournalBarChart(values: chart.values, labels: chart.labels, highlighted: chart.highlighted,
                                   highlightColor: chart.highlightColor, gap: chart.gap, description: chart.description)
            }.padding(AppLayout.inset)
        }
    }
}

private struct JournalDetailsButton: View {
    @State private var details = false
    let title: String
    let subtitle: String
    let rows: () -> [(String, String)]
    var body: some View {
        AppTextButton("Details") { details = true }
            .accessibilityLabel("Details, \(title)")
            .modifier(AppSideSheet(isPresented: $details, title: title, subtitle: subtitle, loop: true) {
                if details {
                    VStack(spacing: .zero) {
                        ForEach(Array(rows().enumerated()), id: \.offset) { _, row in
                            JournalValueRow(label: row.0, value: row.1)
                        }
                    }.padding(.horizontal, AppLayout.inset)
                }
            })
    }
}

private struct JournalValueRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label).loopText(LoopType.caption)
            Spacer()
            Text(value).monospacedDigit().loopText(LoopType.action)
        }.padding(.vertical, AppLayout.headingGap).accessibilityElement(children: .combine)
    }
}
