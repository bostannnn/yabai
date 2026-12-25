import FeatureReaderPreferences
import SwiftUI
import YabaiUI

@MainActor @Observable final class ReadingDefaultsOwner {
  @ObservationIgnored private var directions: [ReadingDirectionLibraryUiState] = []
  @ObservationIgnored private var modes: [ReaderModeLibraryUiState] = []
  @ObservationIgnored private var defaults: [ReadingDefaultsRow] = []

  /// Joined again only when a library list changes.
  func rows(for entry: SourceSettingsEntry) -> [ReadingDefaultsRow] {
    if directions != entry.readingDirectionLibraries || modes != entry.readerModeLibraries {
      directions = entry.readingDirectionLibraries
      modes = entry.readerModeLibraries
      defaults = buildReadingDefaultsRows(directionLibraries: directions, modeLibraries: modes)
    }
    return defaults
  }
}

/// How a server's comics open: direction and layout for each library, set as soon as they are picked.
struct ReadingDefaultsPage: View {
  let entry: SourceSettingsEntry
  let onDirection: (String, ComicReadingDirection) -> Void
  let onMode: (String, ComicReaderMode) -> Void
  @State private var owner = ReadingDefaultsOwner()

  var body: some View {
    let rows = owner.rows(for: entry)
    SettingsPageLine(rows.isEmpty ? "Sync this server to set how each of its libraries opens." : ReadingDefaultsNote)
    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
      if index > 0 { AppDivider() }
      LibraryDefaults(row: row, onDirection: onDirection, onMode: onMode)
    }
  }
}

private struct LibraryDefaults: View {
  let row: ReadingDefaultsRow
  let onDirection: (String, ComicReadingDirection) -> Void
  let onMode: (String, ComicReaderMode) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      AppSectionHeading(row.title)
      DefaultChoicesLayout {
        if let direction = row.direction {
          DefaultChoice(
            label: "Direction", library: row.title, options: ComicReadingDirection.allCases, selected: direction,
            name: \.wordsLabel, glyph: { $0 == .rtl ? "prev" : "next" }) { onDirection(row.libraryId, $0) }
        }
        if let mode = row.mode {
          DefaultChoice(
            label: "Open as", library: row.title, options: ComicReaderMode.allCases, selected: mode,
            name: \.label, glyph: { $0 == .paged ? "pageY" : "scrollY" }) { onMode(row.libraryId, $0) }
        }
      }
    }
  }
}

private struct DefaultChoice<Option: Hashable>: View {
  let label: String
  let library: String
  let options: [Option]
  let selected: Option
  let name: (Option) -> String
  let glyph: (Option) -> String
  let onSelected: (Option) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      AppGroupLabel(label)
      AppSegmentedRow {
        ForEach(options, id: \.self) { option in
          AppSegment(
            name(option), selected: option == selected,
            iconContent: AnyView(LoopGlyph(glyph(option), size: AppLayout.smallIcon))
          ) { onSelected(option) }
            .accessibilityLabel("\(name(option)), \(library)")
        }
      }
    }
  }
}

/// Both choices on one line where the page has room for them; on a phone held upright "Right to left" has none.
private struct DefaultChoicesLayout: Layout {
  private func inline(_ width: CGFloat?) -> Bool {
    guard let width, width.isFinite else { return false }
    return resolveSettingsAdaptiveLayout(widthDp: Int(width)).useInlineChoiceControls
  }
  private func column(_ width: CGFloat, _ count: Int) -> CGFloat {
    (width - AppLayout.sectionGap * CGFloat(count - 1)) / CGFloat(max(1, count))
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    if let width = proposal.width, inline(width) {
      let share = ProposedViewSize(width: column(width, subviews.count), height: nil)
      return CGSize(width: width, height: subviews.map { $0.sizeThatFits(share).height }.max() ?? 0)
    }
    let sizes = subviews.map { $0.sizeThatFits(.init(width: proposal.width, height: nil)) }
    let gaps = AppLayout.gridGap * CGFloat(max(0, subviews.count - 1))
    return CGSize(width: proposal.width ?? sizes.map(\.width).max() ?? 0, height: sizes.map(\.height).reduce(gaps, +))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var origin = bounds.origin
    if inline(bounds.width) {
      let width = column(bounds.width, subviews.count)
      for view in subviews {
        view.place(at: origin, proposal: .init(width: width, height: nil))
        origin.x += width + AppLayout.sectionGap
      }
    } else {
      let share = ProposedViewSize(width: bounds.width, height: nil)
      for view in subviews {
        view.place(at: origin, proposal: share)
        origin.y += view.sizeThatFits(share).height + AppLayout.gridGap
      }
    }
  }
}
