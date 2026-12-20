import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureTranslation
import SwiftUI
import YabaiUI

public struct EpubReaderScreen: View {
    @State private var state: EpubReaderScreenState
    @Environment(\.appTheme) private var theme
    private let translationOverlay: @MainActor (TranslationSession) -> AnyView
    public init(item: ReadableItem, scope: ReaderTaskScope, sessionStore: any ReaderSessionStore,
        documentUri: URL? = nil, documentUriProvider: (@Sendable (ReadableItem) async throws -> URL?)? = nil,
        cachesDirectory: URL = FileManager.default.temporaryDirectory,
        displayPreferences: ReaderDisplayPreferences = ReaderDisplayPreferences(),
        journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
        translation: TranslationService? = nil, fontsDirectory: URL? = nil,
        urlOpener: @escaping EpubExternalURLOpener = epubSystemURLOpener,
        translationOverlay: @escaping @MainActor (TranslationSession) -> AnyView = { _ in AnyView(EmptyView()) },
        onBack: @escaping () -> Void = {}, onCompletionRequested: @escaping () -> Void = {}) {
        _state = State(initialValue: EpubReaderScreenState(item: item, scope: scope, sessionStore: sessionStore,
            documentUri: documentUri, documentUriProvider: documentUriProvider, cachesDirectory: cachesDirectory,
            displayPreferences: displayPreferences, journalReadingSessionRecorder: journalReadingSessionRecorder,
            translation: translation, fontsDirectory: fontsDirectory, urlOpener: urlOpener,
            onBack: onBack, onCompletionRequested: onCompletionRequested))
        self.translationOverlay = translationOverlay
    }
    public var body: some View {
        ReaderSessionLifecycleEffect(lifecycle: state.lifecycle) {
            ZStack {
                state.preferences.theme.colors.page.color.ignoresSafeArea()
                GeometryReader { proxy in
                    ImmersiveReaderOverlay(overlayState: state.overlay, autoHideDelayMillis: 0,
                        pageIndicator: { if state.showsPageFrame, let model = state.publication?.model {
                            EpubPageFrameLabels(publication: model, bookTitle: state.item.title, progress: state.bookProgress,
                                location: .init(currentHref: state.currentHref, currentProgress: state.currentProgress,
                                    currentPage: state.currentPage, pageCount: state.pageCount, secondSpreadPage: state.secondSpreadPage, resourcePage: state.framePage),
                                layoutMode: state.preferences.layoutMode, pageColor: state.preferences.theme,
                                stripHeight: CGFloat(epubViewportSpacing(isLandscape: state.landscape, isCompact: true).containerInset), sideStrip: CGFloat(state.sideStrip))
                        } }, sheet: {
                            EpubFootnoteCard(footnote: state.footnote, pageColor: state.preferences.theme, type: epubFootnoteType(state.preferences),
                                fontsDirectory: state.fontsDirectory, onDismiss: state.dismissFootnote,
                                onGoToNote: { link in state.perform { try await state.goToNote(link) } })
                            if let session = state.translationSession { translationOverlay(session) }
                        }, content: {
                            EpubPageCurlLayer(host: state.curl, backTint: state.preferences.theme.curlBack(), onTouch: state.touched) {
                                ReadiumEpubNavigatorHost(screen: state)
                                if !state.continuousReading { EpubStripTapSurface(screen: state) }
                            }
                            .overlay {
                                if state.continuousReading && state.overlay.isVisible {
                                    EpubScrollChromeEdges(page: state.preferences.theme.colors.page.color, safe: state.safeArea)
                                }
                            }
                            .ignoresSafeArea(.container, edges: state.continuousReading ? .vertical : [])
                            .blur(radius: state.panels.isContentsOpen ? LoopReaderLayout.sheetBlur : 0)
                            .accessibilityHidden(state.panels.isContentsOpen)
                        }, overlay: { EpubReaderChrome(screen: state) })
                    .transformPreference(ReaderBarsVisiblePreference.self) { $0 = false }
                    .accessibilityElement(children: .contain).accessibilityIdentifier(EpubReaderViewportTag)
                    .onChange(of: EpubScreenGeometry(size: proxy.size, safeArea: .init(top: proxy.safeAreaInsets.top, bottom: proxy.safeAreaInsets.bottom,
                        leading: proxy.safeAreaInsets.leading, trailing: proxy.safeAreaInsets.trailing), light: !theme.isDark), initial: true) { _, value in
                        state.configure(window: value.size, safeArea: value.safeArea, appBackgroundIsLight: value.light)
                    }
                }
                ReportReaderOpening(status: state.openingStatus, colors: state.preferences.theme.colors, retry: state.retry)
            }
        }.environment(\.appToastState, state.toast)
            .task(id: state.openAttempt) { do { try await state.open() } catch { state.report(error) } }
            .task { do { try await state.observeStores() } catch { state.report(error) } }
            .onChange(of: state.selection.isSelecting) { _, value in state.curl.isSelectingText = value }
            .onChange(of: state.overlay.isVisible) { _, visible in if !visible { state.panels.close() } }
            .onDisappear { state.lifecycle.disappear(); state.dispose() }
    }
}
private struct EpubScreenGeometry: Equatable { let size: CGSize; let safeArea: ReaderFrameInsets; let light: Bool }

/// Protect the status bar and home indicator only while the toolbar is open.
/// Keeping this outside the navigator leaves the reading position unchanged.
private struct EpubScrollChromeEdges: View {
    let page: Color
    let safe: ReaderFrameInsets

    var body: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            page.frame(height: safe.top)
            LinearGradient(colors: [page, .clear], startPoint: .top, endPoint: .bottom).frame(height: AppLayout.sectionGap)
            Spacer(minLength: ReaderChromeDefaults.noGap)
            LinearGradient(colors: [.clear, page], startPoint: .top, endPoint: .bottom).frame(height: AppLayout.sectionGap)
            page.frame(height: safe.bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The painted frame's taps span the same width as the publication, independently of label visibility.
struct EpubStripTapSurface: View {
    let screen: EpubReaderScreenState
    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: ReaderChromeDefaults.noGap) {
                strip(size: proxy.size)
                HStack(spacing: ReaderChromeDefaults.noGap) {
                    side(width: proxy.size.width)
                    Spacer(minLength: ReaderChromeDefaults.noGap)
                    side(width: proxy.size.width, trailing: true)
                }
                strip(size: proxy.size, bottom: true)
            }
        }
    }
    func tap(at point: CGPoint, in size: CGSize) async throws {
        try await screen.tap(x: Float(point.x), width: Float(size.width))
    }
    private func strip(size: CGSize, bottom: Bool = false) -> some View {
        screen.preferences.theme.colors.page.color
            .frame(height: CGFloat(epubViewportSpacing(isLandscape: screen.landscape, isCompact: true).containerInset))
            .onTapGesture { point in
                let height = CGFloat(epubViewportSpacing(isLandscape: screen.landscape, isCompact: true).containerInset)
                let viewportPoint = CGPoint(x: point.x, y: point.y + (bottom ? size.height - height : 0))
                screen.perform { try await tap(at: viewportPoint, in: size) }
            }
    }
    private func side(width: CGFloat, trailing: Bool = false) -> some View {
        screen.preferences.theme.colors.page.color.frame(width: CGFloat(screen.sideStrip))
            .onTapGesture { point in screen.perform { try await screen.tap(x: Float(point.x + (trailing ? width - CGFloat(screen.sideStrip) : 0)), width: Float(width)) } }
    }
}
