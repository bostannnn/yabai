import CoreModel
import Foundation
import YabaiUI

struct LibraryAppliedFilter: Hashable, Sendable, ModelCopying {
  var panel: LibraryFilterPanel
  var label: String
  var without: LibraryFilterState
  init(panel: LibraryFilterPanel, label: String, without: LibraryFilterState) {
    self.panel = panel
    self.label = label
    self.without = without
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.panel == rhs.panel && textKey(lhs.label) == textKey(rhs.label) && lhs.without == rhs.without
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(panel)
    hasher.combine(textKey(label))
    hasher.combine(without)
  }
}

internal func appliedLibraryFilters(
  state: LibraryFilterState, panels: [LibraryFilterPanel], libraryTitlesById: ModelStringMap<String>
) -> [LibraryAppliedFilter] {
  let hidden = LibraryFilterPanel.allCases.filter { !panels.contains($0) && $0.selectedCount(filterState: state) > 0 }
  return (panels + hidden).flatMap { panel -> [LibraryAppliedFilter] in
    switch panel {
    case .Format:
      return FormatType.allCases.filter { state.formats.contains($0) }.map { value in
        LibraryAppliedFilter(
          panel: panel, label: value.rawValue, without: state.copy { $0.formats.remove(value) })
      }
    case .ReadingStatus:
      return LibraryReadingStatus.allCases.filter { state.readingStatuses.contains($0) }.map {
        value in
        LibraryAppliedFilter(
          panel: panel, label: value.label, without: state.copy { $0.readingStatuses.remove(value) }
        )
      }
    case .Location:
      return LibraryFileLocation.allCases.filter { state.fileLocations.contains($0) }.map { value in
        LibraryAppliedFilter(
          panel: panel, label: value.label, without: state.copy { $0.fileLocations.remove(value) })
      }
    case .Language:
      let ordered = state.languages.sorted { textLess(rootLower($0), rootLower($1)) }
      return LibraryFilterLanguages.grouped(ordered).values.compactMap { codes in
        guard let first = codes.first else { return nil }
        return LibraryAppliedFilter(panel: panel, label: libraryLanguageName(first), without: state.copy {
          for code in codes { $0.languages.remove(code) }
        })
      }
    case .Pages:
      return state.pages.map {
        [
          LibraryAppliedFilter(
            panel: panel, label: libraryPageRangeChipLabel(range: $0),
            without: state.copy { $0.pages = nil })
        ]
      } ?? []
    default:
      return state.selectedValues(panel: panel).map {
        ($0, panel.valueLabel(value: $0, libraryTitlesById: libraryTitlesById))
      }.sorted { textLess(rootLower($0.1), rootLower($1.1)) }.map { value, label in
        LibraryAppliedFilter(
          panel: panel, label: label, without: state.toggling(panel: panel, value: value))
      }
    }
  }
}
public func libraryAppliedFilterCount(state: LibraryFilterState, panels: [LibraryFilterPanel])
  -> Int
{
  appliedLibraryFilters(state: state, panels: panels, libraryTitlesById: [:]).count
}
