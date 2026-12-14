import CoreModel
import FeatureReaderPreferences
import SwiftUI
import YabaiUI

public struct LibraryBookPageLists: View {
  let memberships: [LibraryItemListMembership]
  let onOpenList: (String) -> Void
  public init(memberships: [LibraryItemListMembership], onOpenList: @escaping (String) -> Void) {
    self.memberships = memberships; self.onOpenList = onOpenList
  }
  public var body: some View {
    if !memberships.isEmpty {
      VStack(alignment: .leading, spacing: .zero) {
        AppSheetLabel("In your lists")
        ForEach(memberships, id: \.listId) { membership in
          AppSettingsRow(membership.name, supporting: membership.line, onClick: { onOpenList(membership.listId) })
        }
      }.padding(.top, AppLayout.headingGap)
    }
  }
}
struct LibraryBookPageReading: View {
  let state: LibraryBookPageState
  var body: some View {
    if let item = state.item {
      let direction = state.actionContext.seriesReadingDirectionFor(item)
      let mode = state.actionContext.seriesReaderModeFor(item)
      if direction != nil || mode != nil {
        VStack(alignment: .leading, spacing: .zero) {
          AppSheetLabel("Reading")
          if let direction {
            AppChoiceRow("Direction", options: ComicReadingDirection.allCases, selected: direction,
                         onSelected: { state.actionContext.onSeriesDirectionSelected(item, $0) }, optionLabel: { $0.wordsLabel })
          }
          if let mode {
            AppChoiceRow("Open as", options: ComicReaderMode.allCases, selected: mode,
                         onSelected: { state.actionContext.onSeriesReaderModeSelected(item, $0) }, optionLabel: { $0.label })
          }
        }.padding(.top, AppLayout.headingGap)
      }
    }
  }
}
