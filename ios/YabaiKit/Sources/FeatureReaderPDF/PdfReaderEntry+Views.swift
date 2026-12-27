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
        GeometryReader { proxy in
          let insets = proxy.safeAreaInsets
          let safeArea = ReaderFrameInsets(top: insets.top, bottom: insets.bottom,
                                           leading: insets.leading, trailing: insets.trailing)
          ImmersiveReaderOverlay(overlayState: state.overlay, autoHideDelayMillis: 0, pageIndicator: {
            if state.showsPageNumber {
              ReaderPageNumberPills(numbers: [.init(label: state.position.label)])
            }
          }, sheet: {
            PdfZoomPill(screen: state, safeArea: safeArea)
          }, content: { PdfPageViewport(screen: state, window: proxy.size, displayScale: Float(displayScale)) },
          overlay: { PdfReaderChrome(screen: state, window: proxy.size, safeArea: safeArea) })
          .accessibilityElement(children: .contain).accessibilityIdentifier("pdf-reader-viewport")
        }
        ReportReaderOpening(status: state.openingStatus, colors: theme.comicReaderPageColors, retry: state.retry)
      }
    }
    .task(latest: state.openAttempt) { try? await state.loadDocument() }
    .task(latest: state.documentRevision) { try? await state.inspect() }
    .task(latest: state.renderKey) { try? await state.render() }
    .task { try? await state.observeStores() }
    .onChange(of: state.overlay.isVisible) { _, visible in
      if !visible { state.dismissPages() }
    }
    .onDisappear { state.dispose() }
  }
}
private struct PdfZoomPill: View {
  let screen: PdfReaderScreenState
  let safeArea: ReaderFrameInsets
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    ReaderZoomPillPlace(barsVisible: screen.overlay.isVisible, safeArea: safeArea, darkBars: false) {
      if screen.showsZoomPill {
        ReaderZoomPill(position: screen.position.label, window: { screen.zoomWindow }, onWholePage: screen.wholePage)
          .transition(.opacity)
      }
    }
    .animation(reduced ? nil : AppMotion.effects, value: screen.showsZoomPill)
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
            } else { pageContent(screen.page) }
          } else { PdfNeighbourPage(screen: screen, index: index, window: size) }
        }.offset(x: CGFloat(screen.pager.translation(for: index)))
      }
    }.frame(width: window.width, height: window.height).clipped().contentShape(Rectangle())
      .background(theme.comicReaderPageColors.page.color.ignoresSafeArea())
      .modifier(ReaderTouchSource(onSamples: screen.touch.receive, onCancel: screen.touch.cancel))
      .accessibilityValue("\(Int(((screen.viewport?.scale ?? 1) * 100).rounded()))% zoom")
      .accessibilityAction(named: Text("Zoom in")) { screen.viewport?.animateZoomBy(coroutineScope: screen.scope, zoomFactor: 1.5, focalPoint: size.center) }
      .accessibilityAction(named: Text("Zoom out")) { screen.viewport?.animateZoomBy(coroutineScope: screen.scope, zoomFactor: 1 / 1.5, focalPoint: size.center) }
      .accessibilityAction(named: Text("Reset zoom")) { screen.wholePage() }
      .onChange(of: Configuration(size: size, landscape: window.width > window.height, scale: displayScale), initial: true) { _, value in
        screen.configureViewport(size: value.size, landscape: value.landscape, displayScale: value.scale)
      }
      .task(latest: RenderRequest(page: screen.page.cacheKey, layout: screen.zoomLayout, zoom: screen.viewport?.scale ?? 1, scale: displayScale)) {
        try? await screen.requestRender()
      }
  }
  @ViewBuilder private func pageContent(_ state: PdfPageRenderState) -> some View {
    switch state {
    case .Empty: PdfStatus(message: "No PDF document available.")
    case .Loading: AppCircularProgress(color: nil).foregroundStyle(theme.comicReaderPageColors.text.color)
    case .Error(let message): PdfStatus(message: message)
    case .Ready(let page):
      let layout = screen.zoomLayout
      Image(page.bitmap, scale: 1, label: Text(page.contentDescription)).resizable().interpolation(.high)
        .frame(width: CGFloat(layout.contentSize.width), height: CGFloat(layout.contentSize.height))
        .scaleEffect(CGFloat(screen.viewport?.scale ?? 1))
        .offset(x: CGFloat(screen.viewport?.offset.x ?? 0), y: CGFloat(screen.viewport?.offset.y ?? 0))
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
      theme.comicReaderPageColors.page.color
      if let page = preview.result.ready {
        let layout = pdfPhonePageZoomLayout(viewportSize: window,
          imageSize: .init(width: page.bitmap.width, height: page.bitmap.height), landscape: screen.landscape)
        Image(decorative: page.bitmap, scale: 1).resizable().interpolation(.high)
          .frame(width: CGFloat(layout.contentSize.width), height: CGFloat(layout.contentSize.height))
          .offset(y: CGFloat(pdfPhonePanLayout(pageLayout: layout, landscape: screen.landscape).maxOffsets(scale: 1).y)).accessibilityLabel(page.contentDescription)
      } else {
        Text("\(index + 1)").appTextStyle(DesignTokens.Typography.labelMedium)
          .foregroundStyle(theme.comicReaderPageColors.text.color)
      }
    }.frame(width: CGFloat(window.width), height: CGFloat(window.height)).clipped()
      .task(latest: PreviewKey(revision: screen.documentRevision, index: index)) { try? await preview.load(screen: screen, index: index) }
      .onDisappear { preview.clear() }
  }
}
struct PreviewKey: Hashable { let revision: Int; let index: Int }
private struct PdfStatus: View {
  let message: String
  @Environment(\.appTheme) private var theme
  var body: some View {
    Text(message).appTextStyle(DesignTokens.Typography.bodyLarge)
      .foregroundStyle(theme.comicReaderPageColors.text.color).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
