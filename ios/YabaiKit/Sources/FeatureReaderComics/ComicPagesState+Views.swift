import CoreModel
import FeatureReaderCore
import Observation
import YabaiUI

@MainActor @Observable public final class ObservedComicPages {
  public private(set) var item: ReadableItem
  public private(set) var pages: [ComicPageSpec]
  public private(set) var diagnostic: ComicPagesUnavailableDiagnostic
  public private(set) var attempt = 0
  private let source: any ComicPageSource
  public init(item: ReadableItem, source: any ComicPageSource) {
    self.item = item; self.source = source
    pages = source.getPages(item: item)
    diagnostic = source.pagesUnavailableDiagnostic(item: item)
  }
  public func updateItem(_ value: ReadableItem) {
    guard item != value else { return }
    item = value; reload()
  }
  public func retry() { attempt += 1; reload() }
  private func reload() {
    pages = source.getPages(item: item)
    diagnostic = source.pagesUnavailableDiagnostic(item: item)
  }
  public func observePages() async throws {
    let captured = item
    for try await value in source.observePages(item: captured) {
      try Task.checkCancellation()
      pages = value
    }
  }
  public func observeDiagnostic() async throws {
    for try await value in source.observePagesUnavailableDiagnostic(item: item) {
      try Task.checkCancellation()
      diagnostic = value
    }
  }
}
public func comicReaderPageColors(theme: AppTheme) -> ReaderPageColors {
  theme.comicReaderPageColors
}
