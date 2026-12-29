import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// Every list with its names folded once, so a letter costs only the comparing.
/// The words match as in the Library's search: any case, any order, all in one name.
struct ListsSearchIndex: Sendable {
  private struct Row: Sendable {
    let list: UserList
    let name: String
    let entries: [(entry: UserListEntry, texts: [String])]
  }
  private let rows: [Row]

  init(_ lists: [UserList]) {
    rows = lists.map { list in
      Row(list: list, name: normalizedSearchText(list.name),
          entries: list.entries.map { ($0, [$0.title, $0.context].compactMap { $0 }.map(normalizedSearchText)) })
    }
  }

  func find(_ query: String) -> ListsSearchResult {
    let wanted = words(normalizedSearchText(query))
    guard !wanted.isEmpty else { return ListsSearchResult(lists: [], books: []) }
    func holds(_ text: String) -> Bool { wanted.allSatisfy { literalContains(text, $0) } }
    var found = ModelStringMap<ListsFoundBook>()
    var membership = ModelStringMap<ModelStringSet>()
    for row in rows {
      for (entry, texts) in row.entries where texts.contains(where: holds) {
        if membership[entry.itemId, default: []].insert(row.list.id) {
          found[entry.itemId, default: ListsFoundBook(entry: entry, lists: [])].lists.append(row.list)
        }
      }
    }
    return ListsSearchResult(
      lists: rows.filter { holds($0.name) }.map(\.list).sorted(by: byName),
      books: Array(found.values.sorted { caseInsensitiveCompare($0.entry.title, $1.entry.title) < 0 }.prefix(FoundBookLimit)))
  }
}

extension UserListEntry {
  /// Under the title: a book's author, a comic's series.
  var context: String? {
    primaryText.flatMap { textEquals($0, title) ? nil : $0 } ?? secondaryText
  }
  /// An imported reading order also names issues that aren't in the library. They have no page of their own.
  var isMissingIssue: Bool { itemId.hasPrefix("cbl:") }
}

/// One line of results, as many as the width holds.
struct ListsFoundLine<Value, Row: View>: View {
  @Environment(\.dynamicTypeSize) private var size
  let values: [Value]
  let columns: Int
  let divided: Bool
  @ViewBuilder let row: (Value) -> Row

  var body: some View {
    let margin = AppSearchPanelDefaults.rowMargin
    let across = size.isAccessibilitySize ? 1 : max(1, columns)
    VStack(spacing: .zero) {
      ForEach(Array(stride(from: 0, to: values.count, by: across)), id: \.self) { start in
        HStack(alignment: .top, spacing: AppSearchPanelDefaults.columnGap - margin * 2) {
          ForEach(start..<(start + across), id: \.self) { index in
            VStack(spacing: .zero) {
              if values.indices.contains(index) {
                if divided || start > 0 { AppDivider().padding(.horizontal, margin) }
                row(values[index])
              } else {
                Rectangle().opacity(.zero).frame(height: .zero)
              }
            }.frame(maxWidth: .infinity)
          }
        }
      }
    }.padding(.horizontal, -margin)
  }
}

struct ListsFoundList: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var size
  let presentation: ListPresentation
  let line: String
  let query: String
  let cover: ListCover
  let onClick: () -> Void

  var body: some View {
    let covers = presentation.coverItems
    AppCoverButton("\(presentation.list.name), \(line)", action: onClick) {
      HStack(spacing: AppBookRowDefaults.coverGap) {
        LoopJackets(count: covers.count, width: LoopJacketDefaults.result, slots: 3) { index in
          if covers.indices.contains(index) { cover(covers[index]) }
        }
        VStack(alignment: .leading, spacing: .zero) {
          AppFoundText(presentation.list.name, query: query).loopText(LoopJacketDefaults.name)
            .foregroundStyle(colors.onBackground)
          AppBookRowLine(line)
        }.lineLimit(size.isAccessibilitySize ? 2 : 1).frame(maxWidth: .infinity, alignment: .leading)
        AppSearchArrow()
      }.padding(AppSearchPanelDefaults.rowPadding).frame(minHeight: AppLayout.rowHeight).contentShape(Rectangle())
    }
  }
}

struct ListsFoundBookRow: View {
  @Environment(\.dynamicTypeSize) private var size
  let book: ListsFoundBook
  /// The library's own copy, once it is here.
  let item: ReadableItem?
  let line: String
  let query: String
  let cover: ListCover
  let onClick: () -> Void

  var body: some View {
    let title = item?.libraryBookTitle() ?? book.entry.title
    let lines = size.isAccessibilitySize ? 2 : 1
    AppBookRow(title, titleStyle: AppSearchPanelDefaults.resultTitle, onClick: onClick,
               contentPadding: AppSearchPanelDefaults.rowPadding, coverWidth: AppBookRowDefaults.largeCoverWidth,
               titleLineLimit: lines, highlight: query) {
      cover(item ?? book.entry.asReadableItem())
    } supporting: {
      if let context = book.entry.context, context.caseInsensitiveCompare(title) != .orderedSame {
        AppBookRowLine(context, maxLines: lines, highlight: query)
      }
      AppBookRowLine(line, maxLines: lines)
    } trailing: {
      AppSearchArrow()
    }.accessibilityElement(children: .combine)
  }
}
