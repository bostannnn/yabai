import AppCore
import CoreModel
import FeatureJournal
import FeatureLibrary
import SwiftUI
import YabaiUI

struct FinishedBook {
  let item: ReadableItem
  let entry: ItemJournalEntry?
  let fromList: Bool
  let next: JournalFinishedNext?

  init?(ui: AppUiState) {
    guard let completion = ui.readerCompletionState,
      let current = ui.items.first(where: { textEquals($0.id, completion.itemId) })
        ?? ui.selectedItem.flatMap({ textEquals($0.id, completion.itemId) ? $0 : nil })
    else { return nil }
    item = current
    entry = ui.journalSnapshot.entryByItemId[current.id]
    let list = ui.readerListContext.flatMap { list in
      list.itemIds.contains { textEquals($0, current.id) } ? list : nil
    }
    fromList = list != nil
    next = completion.nextItemId.flatMap { id -> JournalFinishedNext? in
      guard let book = ui.items.first(where: { textEquals($0.id, id) }) else { return nil }
      if let list, let index = list.itemIds.firstIndex(where: { textEquals($0, id) }) {
        return .init(
          item: book, title: book.libraryBookTitle(),
          label: "Up next in \(list.title) · \(index + 1) of \(list.itemIds.count)")
      }
      let series = book.libraryPrimaryText()
      let name = book.librarySecondaryText()
      return .init(
        item: book, title: name ?? series, label: name == nil ? "Up next" : "Up next in \(series)")
    }
  }

  var reference: JournalItemRef {
    .init(
      itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
      itemTitle: item.title, itemPrimaryText: item.libraryPrimaryText(),
      itemSecondaryText: item.librarySecondaryText(), coverUrl: item.coverUrl,
      itemKind: item.kind, format: item.format)
  }
}

// Keep the sheet state across transient view disappearances. The frame sees
// reader teardown even when the presenting destination has already been popped.
@MainActor @Observable final class FinishedPresentation {
  private var id: String?
  private var state: JournalFinishedState?

  func current(_ itemID: String) -> JournalFinishedState? {
    guard let id, textEquals(id, itemID) else { return nil }
    return state
  }

  func show(_ itemID: String, make: () -> JournalFinishedState) {
    guard current(itemID) == nil else { return }
    retainOnly(nil)
    id = itemID
    state = make()
  }

  func retainOnly(_ itemID: String?) {
    guard let id, itemID.map(textKey) != textKey(id) else { return }
    let previous = state
    self.id = nil
    state = nil
    previous?.didDismiss()
  }
}

private struct Draft: Codable {
  let id: String
  let state: JournalFinishedSavedState
}

extension PhoneFrame {
  func updateFinished(_ ui: AppUiState, saved: Binding<Data?>) {
    guard let book = FinishedBook(ui: ui) else {
      finished.retainOnly(nil)
      return
    }
    let id = book.item.id
    let owner = graph.owner
    finished.show(id) {
      let draft = saved.wrappedValue.flatMap { try? JSONDecoder().decode(Draft.self, from: $0) }
      let reference = book.reference
      return JournalFinishedState(
        initialRating: book.entry?.rating, initialReviewText: book.entry?.reviewText ?? "",
        next: book.next, fromList: book.fromList,
        saved: draft.flatMap { textEquals($0.id, id) ? $0.state : nil },
        onSave: { owner.saveJournalEntry(reference, rating: $0, reviewText: $1) },
        onClose: { [weak self] outcome in
          saved.wrappedValue = nil
          let current = owner.uiState
          guard current.readerCompletionState.map({ textKey($0.itemId) }) == textKey(id)
          else { return }
          switch outcome {
          case .dismiss: owner.dismissReaderCompletion()
          case .backToLibrary, .backToList:
            if current.isReading { self?.closeReader() } else { owner.dismissReaderCompletion() }
          case .readNext:
            if FinishedBook(ui: current)?.next != nil {
              owner.startReaderCompletionNextItem()
            } else {
              owner.dismissReaderCompletion()
            }
          }
        })
    }
    let state = finished.current(id)
    state?.next = book.next
    state?.updateEntry(rating: book.entry?.rating, reviewText: book.entry?.reviewText ?? "")
  }
}

struct ReaderFinishedHost: View {
  let frame: PhoneFrame
  let book: FinishedBook
  @Binding var saved: Data?
  @State private var palette = LibraryCoverColorsState()
  @Environment(\.appTheme) private var theme

  var body: some View {
    let owner = frame.graph.owner
    if let state = frame.finished.current(book.item.id) {
      let url = owner.coverImageUrlFor(book.item, variant: .Grid)
      let colors = palette.colors(
        dark: isAppThemeDark(theme), primary: theme.colors.primary,
        onPrimary: theme.colors.onPrimary)
      LibraryAnimatedCoverColors(target: colors ?? fallback) { colors in
        Rectangle().opacity(.zero).journalFinishedSheet(
          state: state, item: book.item, title: book.item.libraryPrimaryText(),
          subtitle: book.item.librarySecondaryText(), colors: colors,
          coverImageUrlProvider: owner.coverImageUrlFor, onCoverVisible: owner.ensureCoverCached,
          dialog: AnyView(FinishedListPresenter(lists: frame.library.lists)))
      }
      .task(id: PaletteKey(url: url.map(textKey), generation: frame.generation)) {
        do { try await palette.load(imageURL: url, palettes: frame.graph.palettes) } catch {
          frame.showFailure(error)
        }
      }
      .onChange(of: state.saved) {
        saved = try? JSONEncoder().encode(Draft(id: book.item.id, state: state.saved))
      }
    }
  }

  private var fallback: AppCoverColors {
    let colors = theme.colors
    let ink = colors.onSurface
    return .init(
      tintStart: colors.surfaceContainerHigh, tintEnd: colors.surfaceContainerHigh,
      content: ink, track: .init(red: ink.red, green: ink.green, blue: ink.blue, alpha: 0.12),
      accent: colors.primary, onAccent: colors.onPrimary, accentContainer: colors.primaryContainer,
      onAccentContainer: colors.onPrimaryContainer)
  }
}
