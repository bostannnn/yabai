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
        LoopSectionTitle("In your lists")
        ForEach(memberships, id: \.listId) { membership in
          AppSettingsRow(membership.name, supporting: membership.line, onClick: { onOpenList(membership.listId) })
        }
      }.padding(.top, AppLayout.headingGap)
    }
  }
}
struct LibraryBookPageReading: View {
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.loopColors) private var colors
  let state: LibraryBookPageState

  var body: some View {
    if let item = state.item {
      let direction = state.actionContext.seriesReadingDirectionFor(item)
      let mode = state.actionContext.seriesReaderModeFor(item)
      if direction != nil || mode != nil {
        VStack(alignment: .leading, spacing: LoopBookLayout.sectionGap) {
          if let direction {
            choices("Direction") {
              ForEach(ComicReadingDirection.allCases, id: \.self) { option in
                LoopBookChoice(option.wordsLabel, glyph: Self.glyph(option),
                               selected: direction == option) {
                  state.actionContext.onSeriesDirectionSelected(item, option)
                }
              }
            }
          }
          if let mode {
            choices("Open as") {
              ForEach(ComicReaderMode.allCases, id: \.self) { option in
                LoopBookChoice(option.label, glyph: Self.glyph(option),
                               selected: mode == option) {
                  state.actionContext.onSeriesReaderModeSelected(item, option)
                }
              }
            }
          }
        }.padding(.horizontal, LoopBookLayout.inset).padding(.bottom, AppLayout.inset)
      }
    }
  }

  static func glyph(_ direction: ComicReadingDirection) -> String { direction == .ltr ? "next" : "prev" }
  static func glyph(_ mode: ComicReaderMode) -> String { mode == .paged ? "book" : "scrollY" }

  private func choices(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    let layout = type >= .xxxLarge ? AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
      : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
    return VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(title).loopText(LoopControlType.hint).foregroundStyle(colors.muted)
      layout { content() }
    }
  }
}
