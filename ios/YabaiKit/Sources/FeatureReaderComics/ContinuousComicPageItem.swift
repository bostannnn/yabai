import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI
import YabaiUI

@MainActor @Observable final class ContinuousComicPageState {
  private(set) var metadata: ComicPageMetadata?
  private(set) var result: ComicPageLoadResult?
  func loadMetadata(item: ReadableItem, page: ComicPageSpec, source: any ComicPageSource, enabled: Bool) async throws {
    guard enabled else { metadata = nil; return }
    let value = try await source.loadPageMetadata(item: item, page: page)
    try Task.checkCancellation(); metadata = value
  }
  func loadImage(item: ReadableItem, page: ComicPageSpec, source: any ComicPageSource, enabled: Bool) async throws {
    guard enabled else { result = nil; return }
    let value = try await source.loadVisiblePage(item: item, page: page)
    try Task.checkCancellation(); result = value
  }
}
struct ContinuousComicPageItem: View {
  let screen: ComicsReaderScreenState
  let page: ComicPageSpec
  let shouldLoadImage: Bool
  let contentWidth: Float
  let fallbackHeight: Float
  @State private var state = ContinuousComicPageState()
  var body: some View {
    Group {
      switch state.result {
      case .success(let image):
        Image(decorative: image, scale: 1).resizable().interpolation(.high)
          .frame(width: CGFloat(contentWidth), height: CGFloat(contentWidth) * CGFloat(image.height) / CGFloat(max(1, image.width)))
          .contentShape(Rectangle()).onTapGesture { screen.overlay.toggle() }
          .accessibilityLabel(page.contentDescription)
      case .failure(let message): ReaderPageMessage(message: message).frame(width: CGFloat(contentWidth), height: CGFloat(placeholderHeight))
      case nil: ReaderPageMessage(message: "Loading page...", isLoading: true).frame(width: CGFloat(contentWidth), height: CGFloat(placeholderHeight))
      }
    }.frame(maxWidth: .infinity, alignment: .top)
      .task(latest: screen.currentPageLoaded) {
        try? await state.loadMetadata(item: screen.item, page: page, source: screen.source, enabled: screen.currentPageLoaded)
      }
      .task(latest: shouldLoadImage) {
        do { try await state.loadImage(item: screen.item, page: page, source: screen.source, enabled: shouldLoadImage) }
        catch { return }
        if shouldLoadImage, state.result != nil { screen.visiblePagesLoaded([page.pageIndex]) }
      }
  }
  private var placeholderHeight: Float {
    continuousReaderPlaceholderHeight(contentWidth: contentWidth, metadata: state.metadata) ?? fallbackHeight
  }
}
