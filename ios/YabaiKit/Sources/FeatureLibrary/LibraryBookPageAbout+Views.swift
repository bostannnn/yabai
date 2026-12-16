import CoreModel
import SwiftUI
import YabaiUI

struct LibraryBookPageAbout: View {
  @Environment(\.libraryTagSorting) private var sorting
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type
  let state: LibraryBookPageState
  var body: some View {
    if let item = state.item, let text = try? state.pageText() {
      VStack(alignment: .leading, spacing: .zero) {
        LoopSectionTitle("About")
        if state.description?.loading == true { LibraryBookDescriptionPlaceholder() }
        else if let description = text.description {
          LibraryExpandableText(state: state.expandable, horizontalPadding: AppLayout.inset, style: LoopType.synopsis)
            .onAppear { state.expandable.update(description) }
            .onChange(of: description) { _, value in state.expandable.update(value) }
        } else {
          Text(item.isLocalImport ? "No description in this file." : "No description from \(item.sourceType.displayName()).")
            .loopText(LoopType.synopsis).foregroundStyle(colors.muted)
            .padding(.horizontal, AppLayout.inset)
        }
        VStack(alignment: .leading, spacing: .zero) {
          ForEach(state.tagRows(sorting: sorting.sortingFor(source: item.sourceType) ?? .init()), id: \.row) { row in
            metadata(row.row.label) {
              AppFlowRow {
                ForEach(state.shownTags(row), id: \.self) { value in
                  AppChip(value, selected: false, enabled: state.onFilterByTag != nil,
                    trailingIcon: state.onFilterByTag == nil ? nil : .ArrowForward,
                    onLongClick: row.row == .GENRE ? nil : {
                      state.sortTag(row: row.row, value: value, context: sorting)
                    }, onLongClickLabel: "Sort this tag") { state.filterByTag(.init(row: row.row, value: value)) }
                }
                let hidden = row.values.count - state.shownTags(row).count
                if hidden > 0 { AppTextButton("+\(hidden) more") { state.unfold(row) } }
              }.environment(\.joinedChips, true)
            }
          }
          ForEach(Array(text.facts.enumerated()), id: \.offset) { _, fact in
            metadata(fact.label) {
              Text(fact.value).loopText(LoopType.body).foregroundStyle(colors.onBackground)
            }
          }
        }.padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
      }
    }
  }

  private func metadata(_ label: String, @ViewBuilder value: () -> some View) -> some View {
    let stacked = type >= .xxxLarge
    let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
      : AnyLayout(HStackLayout(alignment: .top, spacing: AppLayout.headingGap))
    return VStack(spacing: .zero) {
      AppDivider()
      layout {
        Text(label).loopText(LoopType.body).foregroundStyle(colors.muted)
          .frame(width: stacked ? nil : 110, alignment: .leading)
        value().frame(maxWidth: .infinity, alignment: .leading)
      }.padding(.vertical, AppLayout.headingGap)
    }
  }
}
