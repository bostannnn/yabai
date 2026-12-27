import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The host supplies the same small image to the jacket and the palette cache.
public final class ListFolderArt: Sendable {
  public static let variant = LibraryCoverImageVariant.ShelfRow
  let cover: ListCover
  let tones: LibraryCoverURLProvider
  let onCoverVisible: LibraryCoverVisibleAction?

  public init(cover: @escaping ListCover, onCoverVisible: LibraryCoverVisibleAction? = nil,
              tones: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl }) {
    self.cover = cover
    self.tones = tones
    self.onCoverVisible = onCoverVisible
  }
}

// LibraryCoverPlaceholderSpec is private to FeatureLibrary. Keep the seed and
// container swatches in sync until the library exposes its jacket swatches.
func folderJacketTones(_ item: ReadableItem) -> LoopCoverTones {
  func display(_ text: String) -> String? {
    nonblank(trimmed(text.replacingOccurrences(of: "_", with: " ", options: .literal)
      .replacingOccurrences(of: #"[ \t\n\x0B\f\r]+"#, with: " ", options: .regularExpression)))
  }
  var seed = display(item.title) ?? item.format.rawValue
  if item.format.isComicReaderFormat(), let comic = item.comicMetadata,
     let series = comic.series.flatMap(display) {
    let issue = trimmed(comic.issueNumber ?? "")
    if nonblank(literalPrefix(issue, "#") ? String(issue.dropFirst()) : issue) != nil || nonblank(comic.volume) != nil {
      seed = series
    }
  }
  let colors: [UInt32] = [
    0xff0f6e56, 0xff993c1d, 0xff534ab7, 0xff185fa5, 0xff993556, 0xff854f0b,
    0xff3b6d11, 0xff5f5e5a, 0xff0c447c, 0xff3c3489, 0xff72243e, 0xff085041,
  ]
  let hash = Int(kotlinStringHashCode(rootLower(trimmed(seed))))
  let color = Int32(bitPattern: colors[(hash % colors.count + colors.count) % colors.count])
  return loopCoverTones(.init(ambient: color, ambientSecond: color, accent: nil))
}

struct ListFolder: View, Equatable {
  // Moving an existing folder to another slot changes its transform only.
  nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.key == rhs.key && lhs.state === rhs.state && lhs.art === rhs.art && lhs.size == rhs.size
      && textEquals(lhs.line, rhs.line) && lhs.presentation == rhs.presentation
  }

  @Environment(\.listFlight) private var flight
  @Environment(\.libraryCoverImageLoader) private var loader
  @State private var images = ListFolderImages()
  let key: ListFolderKey
  let presentation: ListPresentation
  let line: String
  let size: AppListFolderSize
  let art: ListFolderArt
  let state: ListsScreenState
  var body: some View {
    let books = presentation.folderBooks
    let list = presentation.list
    ListFolderTones(first: books.first, art: art) { tones in
      AppListFolder(words: .init(name: list.name, line: line, marks: presentation.marks),
                    tones: tones, covers: books.count, size: size, onClick: { flight?.tap(key); state.tap(list) }) { index in
        if books.indices.contains(index) {
          let item = books[index]
          art.cover(item).environment(\.libraryCoverImageLoader,
            ListFolderImages.Loader(base: loader, images: images, index: index, id: item.id))
        }
      }
      .onAppear { flight?.images[key] = images }
      .onDisappear {
        if flight?.images[key] === images { flight?.images[key] = nil }
      }
      .accessibilityIdentifier("list-folder-\(list.id)")
      #if os(iOS)
      .contentShape(.contextMenuPreview, AppListFolderDefaults.shape)
      #endif
      .appContextMenu(state.menu(list))
    }
  }
}

/// One palette path for the drawer and its open page, including cache misses.
struct ListFolderTones<Content: View>: View {
  let first: ReadableItem?
  let art: ListFolderArt
  @ViewBuilder let content: (LoopCoverTones?) -> Content
  @Environment(\.libraryCoverPalettes) private var palettes
  @Environment(\.libraryCoverGeneration) private var generation
  @Environment(\.loopColors) private var colors
  private struct Key: Hashable {
    let item: ReadableItem?
    let url: [UInt16]?
    let generation: Int64
  }
  @State private var resolved: (key: Key, tones: LoopCoverTones)?

  var body: some View {
    let url = colors.highContrast ? nil : first.flatMap { nonblank(art.tones($0, ListFolderArt.variant)) }
    let key = Key(item: first, url: url.map(textKey), generation: generation)
    let known = palettes?.inMemory(url)
    let tones = first.map { book in
      if let known { return loopCoverTones(known) }
      if let resolved, resolved.key == key { return resolved.tones }
      return url == nil ? folderJacketTones(book) : loopCoverTones(nil)
    }
    content(tones)
      .task(latest: key) {
        guard known == nil, let url, let palettes, let book = first else { return }
        let swatches = await palettes.swatches(url)
        guard !Task.isCancelled else { return }
        resolved = (key, swatches.map { loopCoverTones($0) } ?? folderJacketTones(book))
      }
  }
}
