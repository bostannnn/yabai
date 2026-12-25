import SwiftUI
import YabaiUI

struct JournalHeader: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduced
    let state: JournalScreenState
    let wide: Bool

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(spacing: AppLayout.gridGap))
            : AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
        layout {
            HStack(spacing: AppLayout.headingGap) {
                let name = Text(state.periodName).font(AppJournalTypography.period.font)
                let year = Text(" " + journalDateText(state.selected, "yyyy", state.time.timeZone))
                    .font(AppJournalTypography.year.font).foregroundStyle(colors.muted)
                Text("\(name)\(state.saved.yearSelected ? Text("") : year)")
                    .appTextStyle(AppJournalTypography.period).foregroundStyle(colors.onBackground)
                    .lineLimit(1).minimumScaleFactor(0.55).accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
