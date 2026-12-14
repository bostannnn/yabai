import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import SwiftUI
import YabaiUI

public struct PdfReaderScreen: View {
  @State private var state: PdfReaderScreenState
  @Environment(\.appTheme) private var theme
  @Environment(\.displayScale) private var displayScale
  public init(item: ReadableItem, scope: ReaderTaskScope, documentUri: URL? = nil,
    documentUriProvider: (@Sendable (ReadableItem) async throws -> URL?)? = nil,
    sessionStore: (any ReaderSessionStore)? = nil,
    journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
    pageNumberPreferences: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore(),
    openMode: ReaderOpenMode = .Default, onBack: @escaping () -> Void = {},
    onCompletionRequested: @escaping () -> Void = {}) {
    _state = State(initialValue: PdfReaderScreenState(item: item, scope: scope, documentUri: documentUri,
      documentUriProvider: documentUriProvider, sessionStore: sessionStore,
      journalReadingSessionRecorder: journalReadingSessionRecorder, pageNumberPreferences: pageNumberPreferences,
      openMode: openMode, onBack: onBack, onCompletionRequested: onCompletionRequested))
  }
  public var body: some View {
    ReaderSessionLifecycleEffect(lifecycle: state.lifecycle) {
      ZStack {
        readerOverlayTokens(theme: theme).colors.fallbackPage.color.ignoresSafeArea()
        GeometryReader { proxy in
          ImmersiveReaderOverlay(overlayState: state.overlay, autoHideDelayMillis: 0, pageIndicator: {
            if state.pageNumbersVisible && state.pageCount > 0 {
              ReaderPageNumberPills(numbers: [.init(label: "\(state.safePageIndex + 1) / \(state.pageCount)")])
            }
          }, content: { PdfPageViewport(screen: state, window: proxy.size, displayScale: Float(displayScale)) },
          overlay: { PdfReaderChrome(screen: state, window: proxy.size) })
          .accessibilityElement(children: .contain).accessibilityIdentifier("pdf-reader-viewport")
        }
        ReportReaderOpening(status: state.openingStatus, retry: state.retry)
      }
    }
    .task(id: state.openAttempt) { try? await state.loadDocument() }
    .task(id: state.documentRevision) { try? await state.inspect() }
    .task(id: state.renderKey) { try? await state.render() }
    .task { try? await state.observeStores() }
    .onDisappear { state.dispose() }
  }
}
struct PdfPageViewport: View {
  let screen: PdfReaderScreenState
  let window: CGSize
  let displayScale: Float
  @Environment(\.appTheme) private var theme
  var body: some View {
    let size = ReaderIntSize(width: Int(window.width), height: Int(window.height))
    ZStack {
      ForEach(screen.pager.visiblePages, id: \.self) { index in
        Group {
          if index == screen.safePageIndex {
            if let previous = screen.page.ready, previous.pageIndex != index {
              // A new settled page may use its preview until the full render arrives.
              PdfNeighbourPage(screen: screen, index: index, window: size)
            } else { pageContent(screen.page, active: true) }
          } else { PdfNeighbourPage(screen: screen, index: index, window: size) }
        }.offset(x: CGFloat(screen.pager.translation(for: index)))
      }
    }.frame(width: window.width, height: window.height).clipped().contentShape(Rectangle())
      .modifier(ReaderTouchSource(onSamples: screen.touch.receive, onCancel: screen.touch.cancel))
      .accessibilityValue("\(Int(((screen.viewport?.scale ?? 1) * 100).rounded()))% zoom")
      .accessibilityAction(named: Text("Zoom in")) { screen.viewport?.animateZoomBy(coroutineScope: screen.scope, zoomFactor: 1.5, focalPoint: size.center) }
      .accessibilityAction(named: Text("Zoom out")) { screen.viewport?.animateZoomBy(coroutineScope: screen.scope, zoomFactor: 1 / 1.5, focalPoint: size.center) }
      .accessibilityAction(named: Text("Reset zoom")) { screen.viewport?.animateReset(coroutineScope: screen.scope) }
      .onChange(of: Configuration(size: size, landscape: window.width > window.height, scale: displayScale), initial: true) { _, value in
        screen.configureViewport(size: value.size, landscape: value.landscape, displayScale: value.scale)
      }
      .task(id: RenderRequest(page: screen.page.cacheKey, layout: screen.zoomLayout, zoom: screen.viewport?.scale ?? 1, scale: displayScale)) {
        try? await screen.requestRender()
      }
  }
  @ViewBuilder private func pageContent(_ state: PdfPageRenderState, active: Bool) -> some View {
    switch state {
    case .Empty: PdfStatus(message: "No PDF document available.")
    case .Loading: AppCircularProgress()
    case .Error(let message): PdfStatus(message: message)
    case .Ready(let page):
      let layout = screen.zoomLayout
      Image(page.bitmap, scale: 1, label: Text(page.contentDescription)).resizable().interpolation(.high)
        .frame(width: CGFloat(layout.contentSize.width), height: CGFloat(layout.contentSize.height))
        .scaleEffect(CGFloat(active ? screen.viewport?.scale ?? 1 : 1))
        .offset(x: CGFloat(active ? screen.viewport?.offset.x ?? 0 : 0), y: CGFloat(active ? screen.viewport?.offset.y ?? 0 : 0))
        .accessibilityIdentifier("pdf-page-image-\(page.pageIndex + 1)")
    }
  }
  private struct Configuration: Equatable { let size: ReaderIntSize; let landscape: Bool; let scale: Float }
  private struct RenderRequest: Hashable { let page: String; let layout: ReaderZoomLayout; let zoom: Float; let scale: Float }
}
struct PdfNeighbourPage: View {
  let screen: PdfReaderScreenState
  let index: Int
  let window: ReaderIntSize
  @State private var preview = PdfPreviewItemState()
  @Environment(\.appTheme) private var theme
  var body: some View {
    ZStack {
      readerOverlayTokens(theme: theme).colors.fallbackPage.color
      if let page = preview.result.ready {
        let layout = pdfPhonePageZoomLayout(viewportSize: window,
          imageSize: .init(width: page.bitmap.width, height: page.bitmap.height), landscape: screen.landscape)
        Image(decorative: page.bitmap, scale: 1).resizable().interpolation(.high)
          .frame(width: CGFloat(layout.contentSize.width), height: CGFloat(layout.contentSize.height))
          .offset(y: CGFloat(pdfPhonePanLayout(pageLayout: layout, landscape: screen.landscape).maxOffsets(scale: 1).y)).accessibilityLabel(page.contentDescription)
      } else { PdfPreviewFallback(pageIndex: index) }
    }.frame(width: CGFloat(window.width), height: CGFloat(window.height)).clipped()
      .task(id: PreviewKey(revision: screen.documentRevision, index: index)) { try? await preview.load(screen: screen, index: index) }
      .onDisappear { preview.clear() }
  }
}
struct PreviewKey: Hashable { let revision: Int; let index: Int }
private struct PdfStatus: View {
  let message: String
  @Environment(\.appTheme) private var theme
  var body: some View {
    Text(message).appTextStyle(DesignTokens.Typography.bodyLarge)
      .foregroundStyle(theme.colors.onSurfaceVariant.color).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
