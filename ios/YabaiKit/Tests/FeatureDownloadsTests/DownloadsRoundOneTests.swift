#if os(macOS)
  import CoreModel
  import SwiftUI
  import Testing

  @testable import FeatureDownloads

  @MainActor struct DownloadsRoundOneTests {
    @Test func changedCatalogForUnchangedEntry() throws {
      let now = at(2026, 10, 23, 9, 15)
      let entry = testEntry(status: .Completed, done: ["book-1"], completedAt: now)
      let snapshot = DownloadEntriesSnapshot(entries: [entry])
      let book = ReadableItem(
        id: "book-1", sourceType: .KAVITA, libraryId: "library", title: "The Glass Hotel",
        format: .EPUB, coverUrl: "cover", bookMetadata: .init(author: "Emily St. John Mandel"))
      var resolved: [String] = []
      func root(revision: Int) -> some View {
        Color.clear.modifier(
          DownloadsSheet(
            isPresented: .constant(true), snapshot: snapshot, itemsRevision: revision,
            itemResolver: { id in
              resolved.append(id)
              return revision == 0 ? nil : book
            }, coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in },
            onDismiss: {}, onCancel: { _ in }, onRemove: { _ in }, onRetry: { _ in },
            onClearCompleted: {}, onReadEntry: { _ in }, onOpenBookPage: { _, _ in }))
      }
      let host = NSHostingView(rootView: root(revision: 0))
      host.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
      host.layoutSubtreeIfNeeded()
      #expect(!resolved.isEmpty)
      resolved.removeAll()
      host.rootView = root(revision: 1)
      host.layoutSubtreeIfNeeded()
      #expect(resolved == ["book-1"])
      resolved.removeAll()
      host.rootView = root(revision: 1)
      host.layoutSubtreeIfNeeded()
      #expect(resolved.isEmpty)

      let state = DownloadsSheetState()
      state.update(snapshot, now: now, zone: .gmt)
      guard case .entry(let fallback) = state.elements.last else {
        Issue.record("Missing fallback")
        return
      }
      #expect(fallback.title == "book-1")
      let ids = state.motionIDs
      state.refreshItems { _ in book }
      guard case .entry(let row) = state.elements.last else {
        Issue.record("Missing book")
        return
      }
      #expect(row.title == "The Glass Hotel")
      #expect(row.item?.coverUrl == "cover")
      #expect(row.line == "Emily St. John Mandel · 09:15")
      #expect(state.elements.map(\.id) == ids)
    }
  }
#endif
