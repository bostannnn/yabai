import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import SwiftUI
import YabaiUI

public struct ComicsReaderScreen: View {
  private let item: ReadableItem
  @State private var state: ComicsReaderScreenState
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.appTheme) private var theme
  public init(item: ReadableItem, pageSource: any ComicPageSource,
    progressStore: any ComicReaderProgressStore, preferencesStore: any ComicReaderPreferencesStore,
    scope: TaskScope, journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
    pageNumberPreferences: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore(),
    onBack: @escaping () -> Void, openMode: ReaderOpenMode = .Default,
    readerWorkCoordinator: ReaderWorkCoordinator? = nil, onNextItemRequested: @escaping () -> Void = {},
    frameClock: any ReaderFrameClock = readerUIFrameClock(), sleep: @escaping ComicReaderSleep = comicReaderSleep) {
    self.item = item
    _state = State(initialValue: ComicsReaderScreenState(item: item, pageSource: pageSource,
      progressStore: progressStore, preferencesStore: preferencesStore, scope: scope, clock: frameClock,
      sleep: sleep, pageNumberPreferences: pageNumberPreferences, journalReadingSessionRecorder: journalReadingSessionRecorder,
      openMode: openMode, coordinator: readerWorkCoordinator, onBack: onBack, onCompletion: onNextItemRequested))
  }
  public var body: some View {
    ZStack {
      theme.comicReaderPageColors.page.color.ignoresSafeArea()
      if let reader = state.reader, !state.pages.isEmpty {
        ReaderSessionLifecycleEffect(lifecycle: state.lifecycle) {
          content(reader)
        }
      }
      ReportReaderOpening(status: state.openingStatus, colors: comicReaderPageColors(theme: theme), retry: { state.observed.retry() })
    }
      .onLatest(of: item, initial: true) { _, value in state.observed.updateItem(value) }
      .onLatest(of: state.pages, initial: true) { _, _ in try? state.installPages() }
      .task(latest: ObservationKey(item: item, attempt: state.observed.attempt)) {
        try? await state.observed.observePages()
      }
      .task(latest: ObservationKey(item: item, attempt: state.observed.attempt)) { try? await state.observed.observeDiagnostic() }
      .task { try? await state.observeStores() }
      .task(latest: state.pages.isEmpty) { if !state.pages.isEmpty { try? await state.openingTimeout() } }
      .task(latest: state.currentPageLoaded) { try? await state.armPreviews() }
      .onLatest(of: state.currentPageLoaded) { _, loaded in if loaded, let r = state.reader { state.visiblePagesLoaded([r.currentPage]) } }
      .task(latest: persistenceKey) { try? await state.saveDebounced() }
      .onLatest(of: state.canPersist, initial: true) { _, ready in if ready { state.persistPosition() } }
      .onLatest(of: preferencesKey, initial: true) { _, _ in state.persistPreferences() }
  }
  private func content(_ reader: ComicsReaderState) -> some View {
    GeometryReader { proxy in
      let size = ReaderIntSize(width: Int(proxy.size.width), height: Int(proxy.size.height))
      let layout = ComicReaderSpreadLayout(screen: state, reader: reader, window: proxy.size)
      let spreads = layout.spreads
      let current = layout.current
      let insets = proxy.safeAreaInsets
      let safe = ReaderFrameInsets(top: insets.top, bottom: insets.bottom, leading: insets.leading, trailing: insets.trailing)
      let settings = state.panel == .settings
      let zoom = state.zoomPill(for: current)
      let page = settings ? state.previewSize(in: ReaderSize(proxy.size), spread: current).cgSize : proxy.size
      ImmersiveReaderOverlay(overlayState: state.overlay, autoHideDelayMillis: 0, pageIndicator: {
        if state.pageNumbersVisible && zoom == nil && !settings {
          ReaderPageNumberPills(numbers: (try? current?.pageNumbers(pageCount: state.pages.count, containerSize: size, pageFitMode: reader.pageFitMode))
            ?? [.init(label: comicPageNumberLabel(pageIndex: reader.currentPage, pageCount: state.pages.count))])
        }
      }, sheet: {
        ReaderZoomPillPlace(barsVisible: state.overlay.isVisible, safeArea: safe, darkBars: true) {
          if let zoom {
            ReaderZoomPill(position: layout.position.positionLabel, window: { zoom.window }, onWholePage: state.showWholePage)
              .transition(.opacity)
          }
        }.animation(reduced ? nil : AppMotion.effects, value: zoom != nil)
      }, content: {
        ZStack {
          if reader.readerMode == .paged { ComicsPagedReaderSurface(screen: state, spreads: spreads) }
          else { ComicsContinuousReaderSurface(screen: state, reader: reader) }
        }.id(SurfaceKey(mode: reader.readerMode, count: state.pages.count,
          first: state.pages.first.map { textKey($0.id) }, last: state.pages.last.map { textKey($0.id) }))
        .readerSettingsPreview(settings, transform: layout.previewTransform(safeArea: safe, page: page))
      }, overlay: {
        ComicsReaderChrome(screen: state, reader: reader, layout: layout, safeArea: safe)
      })
      .onChange(of: state.overlay.isVisible) { _, visible in
        if !visible { state.panel = .none }
      }
      .accessibilityElement(children: .contain).accessibilityIdentifier("comic-reader-viewport")
      .task(latest: PlanKey(pages: state.pages, page: reader.currentPage, direction: reader.readingDirection,
        mode: reader.spreadMode, double: layout.double, enabled: state.currentPageLoaded)) {
          try? await state.plan.load(item: item, pages: state.pages, source: state.source,
            currentPage: reader.currentPage, useDoublePageSpreads: layout.double, enabled: state.currentPageLoaded, coordinator: state.coordinator)
        }
    }
  }
  private var persistenceKey: PersistenceKey {
    .init(ready: state.canPersist, page: state.reader?.currentPage, anchor: state.reader?.resumeAnchorPage,
      segment: state.reader?.resumeSegment, ratio: state.reader?.resumeScrollOffsetRatio,
      direction: state.reader?.readingDirection, mode: state.reader?.readerMode, count: state.pages.count)
  }
  private var preferencesKey: PreferencesKey {
    .init(ready: state.preferencesRestoreCompleted, mode: state.reader?.readerMode, direction: state.reader?.readingDirection,
      fit: state.reader?.pageFitMode, spread: state.reader?.spreadMode, turn: state.reader?.pageTurnStyle)
  }
  private struct ObservationKey: Hashable { let item: ReadableItem; let attempt: Int }
  private struct SurfaceKey: Hashable { let mode: ComicReaderMode; let count: Int; let first: [UInt16]?; let last: [UInt16]? }
  private struct PlanKey: Hashable { let pages: [ComicPageSpec]; let page: Int; let direction: ComicReadingDirection; let mode: ComicSpreadMode; let double: Bool; let enabled: Bool }
  private struct PersistenceKey: Hashable {
    let ready: Bool; let page: Int?; let anchor: Int?; let segment: ComicPageSegment?; let ratio: Float?
    let direction: ComicReadingDirection?; let mode: ComicReaderMode?; let count: Int
  }
  private struct PreferencesKey: Hashable {
    let ready: Bool; let mode: ComicReaderMode?; let direction: ComicReadingDirection?
    let fit: ComicPageFitMode?; let spread: ComicSpreadMode?; let turn: PageTurnStyle?
  }
}

/// The pager, dock and preview strip share one snapshot of the reader's geometry and metadata.
struct ComicReaderSpreadLayout {
  let window: CGSize
  let double: Bool
  let spreads: [ComicPageSpread]
  let spreadIndex: ComicSpreadIndex
  let position: ComicDockPosition
  let current: ComicPageSpread?
  var landscape: Bool { window.width > window.height }

  func previewTransform(safeArea: ReaderFrameInsets, page: CGSize) -> (scale: CGFloat, center: CGPoint) {
    // The transform uses window coordinates. The existing surface starts at the safe area's origin.
    let full = CGSize(width: window.width + safeArea.leading + safeArea.trailing,
      height: window.height + safeArea.top + safeArea.bottom)
    let transform = readerPreviewTransform(window: full, safeArea: safeArea, landscape: landscape,
      sheet: full.height * LoopPageLayout.settingsFraction, page: page)
    return (transform.scale, CGPoint(x: transform.center.x - safeArea.leading, y: transform.center.y - safeArea.top))
  }

  @MainActor init(screen: ComicsReaderScreenState, reader: ComicsReaderState, window: CGSize) {
    self.window = window
    double = shouldUseDoublePageSpreads(spreadMode: reader.readerMode == .paged ? reader.spreadMode : .Single,
      maxWidthDp: Float(window.width), maxHeightDp: Float(window.height), pageCount: screen.pages.count)
    spreads = buildComicPageSpreads(pages: screen.pages, readingDirection: reader.readingDirection,
      useDoublePageSpreads: double, pageMetadataById: screen.plan.state.metadataByPageId)
    spreadIndex = ComicSpreadIndex(spreads: spreads, double: double, pageCount: screen.pages.count)
    if reader.readerMode == .paged {
      let index = spreadIndex[reader.pagedResumePage]
      current = spreads.indices.contains(index) ? spreads[index] : nil
      position = spreads.comicDockPosition(spreadIndex: index, pageCount: screen.pages.count)
    } else {
      current = nil
      position = .init(spreadIndex: reader.currentPage, indexes: [reader.currentPage], pageCount: screen.pages.count)
    }
  }
}
