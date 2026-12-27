import SwiftUI
import YabaiUI

struct JournalHeader: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduced
    #if os(macOS)
    @Environment(\.dynamicTypeSize) private var type
    private var scale: CGFloat { type.phoneBodyPoints / DynamicTypeSize.large.phoneBodyPoints }
    #else
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    #endif
    let state: JournalScreenState
    let wide: Bool

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(spacing: AppLayout.gridGap))
            : AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
        layout {
            HStack(spacing: AppLayout.headingGap) {
                let name = Text(state.periodName)
                let year = Text(" " + journalDateText(state.selected, "yyyy", state.time.timeZone))
                    .font(LoopType.scaled(AppJournalTypography.year, by: scale).font).foregroundStyle(colors.muted)
                Text("\(name)\(state.saved.yearSelected ? Text("") : year)")
                    // SwiftUI shrinks the glyphs to fit, but keeps explicit tracking and line height.
                    .font(LoopType.scaled(AppJournalTypography.period, by: scale).font)
                    .tracking(AppJournalTypography.period.letterSpacing).foregroundStyle(colors.onBackground)
                    .lineLimit(1).minimumScaleFactor(0.3).accessibilityAddTraits(.isHeader)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                arrow(.KeyboardArrowLeft, "Previous period", state.canPrevious, -1)
                arrow(.KeyboardArrowRight, "Next period", state.canNext, 1)
            }
            HStack(spacing: AppLayout.tinyGap) {
                segment("Month", year: false)
                segment("Year", year: true)
            }.padding(AppLayout.smallGap).background(colors.soft, in: Capsule())
                .frame(width: wide ? 240 : nil)
        }
    }

    private func arrow(_ icon: AppIcons, _ label: String, _ enabled: Bool, _ direction: Int) -> some View {
        AppCoverButton(label, action: { state.shift(direction) }) {
            AppIcon(icon).foregroundStyle(colors.onBackground)
                .frame(width: AppLayout.iconButtonSize, height: AppLayout.iconButtonSize)
                .background(colors.soft, in: Circle())
        }.disabled(!enabled)
    }

    private func segment(_ label: String, year: Bool) -> some View {
        let selected = state.saved.yearSelected == year
        return AppCoverButton(label, action: { state.selectYear(year) }) {
            Text(label).journalText(AppTypography.chip).padding(.horizontal, AppLayout.controlInset)
                .frame(maxWidth: .infinity).frame(minHeight: AppLayout.chipHeight)
                .foregroundStyle(selected ? colors.onAction : colors.muted)
                .background(colors.action.opacity(selected ? 1 : 0), in: Capsule())
        }.accessibilityAddTraits(selected ? .isSelected : [])
            .animation(reduced ? nil : AppMotion.effects, value: selected)
    }
}
