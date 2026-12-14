import CoreModel
import SwiftUI
import YabaiUI

struct LibraryBookPageAbout: View {
  @Environment(\.libraryTagSorting) private var sorting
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
        }
        ForEach(state.tagRows(sorting: sorting.sortingFor(source: item.sourceType) ?? .init()), id: \.row) { row in
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            LibraryBookPageRowLabel(text: row.row.label)
            AppFlowRow {
              ForEach(state.shownTags(row), id: \.self) { value in
                // Match Kotlin: without a filter callback the chip is disabled.
                AppChip(value, selected: false, enabled: state.onFilterByTag != nil, onLongClick: row.row == .GENRE ? nil : {
                  state.sortTag(row: row.row, value: value, context: sorting)
                }, onLongClickLabel: "Sort this tag") { state.filterByTag(.init(row: row.row, value: value)) }
              }
              let hidden = row.values.count - state.shownTags(row).count
              if hidden > 0 { AppTextButton("+\(hidden) more") { state.unfold(row) } }
            }
          }.padding(.horizontal, AppLayout.inset).padding(.top, AppLayout.headingGap)
        }
        VStack(alignment: .leading, spacing: AppLayout.countGap) {
          ForEach(Array(text.facts.enumerated()), id: \.offset) { _, fact in
            HStack(alignment: .top, spacing: AppLayout.headingGap) {
              LibraryBookPageRowLabel(text: fact.label).frame(width: LibraryBookPageFactLabelWidth, alignment: .leading)
              Text(fact.value).appTextStyle(DesignTokens.Typography.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
            }
          }
        }.padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
      }
    }
  }
}
private let LibraryBookPageFactLabelWidth: CGFloat = 110
private struct LibraryBookPageRowLabel: View {
  @Environment(\.appTheme) private var theme
  let text: String
  var body: some View {
    Text(text).appTextStyle(DesignTokens.Typography.bodySmall).foregroundStyle(theme.colors[.onSurfaceVariant].color)
  }
}
