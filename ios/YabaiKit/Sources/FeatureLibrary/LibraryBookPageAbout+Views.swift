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
        Text("About").loopText(LoopBookLayout.heading).foregroundStyle(colors.onBackground)
          .accessibilityAddTraits(.isHeader)
          .padding(.horizontal, LoopBookLayout.inset).padding(.bottom, LoopBookLayout.sectionTitleGap)
        if state.description?.loading == true { LibraryBookDescriptionPlaceholder() }
        else if let description = text.description {
          LibraryExpandableText(state: state.expandable, horizontalPadding: LoopBookLayout.inset, style: LoopBookLayout.synopsis)
            .onAppear { state.expandable.update(description) }
            .onChange(of: description) { _, value in state.expandable.update(value) }
        } else {
          Text(item.isLocalImport ? "No description in this file." : "No description from \(item.sourceType.displayName()).")
            .loopText(LoopBookLayout.synopsis).foregroundStyle(colors.onBackground)
            .padding(.horizontal, LoopBookLayout.inset)
        }
        VStack(alignment: .leading, spacing: .zero) {
          ForEach(state.tagRows(sorting: sorting.sortingFor(source: item.sourceType) ?? .init()), id: \.row) { row in
            metadata(row.row.label) {
              // Reserve one touch target per tag. Keep short pairs on the same line.
              let layout = row.values.count > 2 || type >= .xxxLarge
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
                : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
              layout {
                links(row, sorting: sorting)
              }.environment(\.bookFactLinks, true)
            }
          }
          ForEach(Array(text.facts.enumerated()), id: \.offset) { _, fact in
            metadata(fact.label) {
              Text(fact.value).loopText(LoopBookLayout.fact).foregroundStyle(colors.onBackground)
            }
          }
        }.padding(.horizontal, LoopBookLayout.inset).padding(.vertical, AppLayout.headingGap)
      }
    }
  }

  @ViewBuilder private func links(_ row: LibraryBookPageTagRow, sorting: LibraryTagSortingContext) -> some View {
    ForEach(state.shownTags(row), id: \.self) { value in
      let chip = LibraryBrowseChip(row: row.row, value: value)
      let filter = state.onFilterByTag != nil && state.canFilterByTag(chip)
      let sortable = row.row != .GENRE && row.row != .MOOD
      if filter || sortable {
        AppChip(value, selected: false, trailingIcon: filter ? .ArrowForward : nil,
          onLongClick: sortable ? {
            state.sortTag(row: row.row, value: value, context: sorting)
          } : nil, onLongClickLabel: "Sort this tag") {
            if filter { state.filterByTag(chip) }
            else { state.sortTag(row: row.row, value: value, context: sorting) }
          }
      } else {
        Text(value).loopText(LoopBookLayout.fact).foregroundStyle(colors.onBackground)
      }
    }
    let hidden = row.values.count - state.shownTags(row).count
    if hidden > 0 { AppTextButton("+\(hidden) more") { state.unfold(row) } }
  }

  private func metadata(_ label: String, @ViewBuilder value: () -> some View) -> some View {
    let name = Text(label).loopText(LoopBookLayout.label).foregroundStyle(colors.muted)
    return VStack(alignment: .leading, spacing: .zero) {
      AppDivider()
      if type >= .xxxLarge {
        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
          name
          value()
        }.padding(.vertical, AppLayout.headingGap)
      } else {
        HStack(alignment: .top, spacing: AppLayout.headingGap) {
          name.frame(width: LoopBookLayout.factColumn, alignment: .leading)
            .frame(minHeight: LoopBookLayout.factHeight)
          value().frame(maxWidth: .infinity, minHeight: LoopBookLayout.factHeight, alignment: .leading)
        }.fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}
