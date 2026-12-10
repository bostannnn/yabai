#if canImport(ReadiumNavigator)
import CoreModel
import FeatureReaderCore
import FeatureTranslation
import Foundation
@preconcurrency import ReadiumNavigator
@preconcurrency import ReadiumShared
import SwiftUI
import UIKit
import WebKit
import YabaiUI

@MainActor final class EpubReadiumPublication: EpubPublicationServing {
    let adapter: ReadiumEpubAdapter
    init(_ adapter: ReadiumEpubAdapter) { self.adapter = adapter }
    var model: EpubPublicationModel { adapter.model }
    func loadProgression(_ progression: Double) async throws { try await adapter.loadProgression(progression) }
    func locate(_ link: EpubLink) async throws -> EpubLocator? {
        let value = await adapter.publication.locate(ReadiumEpubAdapter.readiumLink(link))
        try Task.checkCancellation()
        return try value.map(ReadiumEpubAdapter.epubLocator)
    }
    func footnote(_ link: EpubLink) async throws -> EpubFootnoteContent? { try await adapter.extractEpubFootnoteOrNull(link) }
    func close() { adapter.close() }
}

@MainActor final class ReadiumEpubNavigatorDriver: NSObject, EpubNavigatorDriving, EPUBNavigatorDelegate, WKScriptMessageHandler {
    let controller: EPUBNavigatorViewController
    weak var screen: EpubReaderScreenState?
    let locations: AsyncStream<EpubNavigatorLocation>
    private let continuation: AsyncStream<EpubNavigatorLocation>.Continuation
    private var locationTask: Task<Void, any Error>?
    private var generation = 0
    private var preferences: EpubReaderPreferences
    var insets = ReaderFrameInsets() { didSet { if insets != oldValue { controller.viewIfLoaded?.setNeedsLayout() } } }
    var currentLocation: EpubLocator? { controller.currentLocation.flatMap { try? ReadiumEpubAdapter.epubLocator($0) } }
    var effectiveReadingProgression: EpubReadingProgression { controller.settings.readingProgression == .rtl ? .RTL : .LTR }
    init(publication: EpubReadiumPublication, screen: EpubReaderScreenState) throws {
        self.screen = screen; preferences = screen.preferences
        let stream = AsyncStream<EpubNavigatorLocation>.makeStream(bufferingPolicy: .bufferingNewest(16))
        locations = stream.stream; continuation = stream.continuation
        let configuration = EpubNavigatorConfiguration(pageGutterPx: screen.sideStrip > 0 ? EpubSpreadPageGutterPx : nil, fontsDirectory: screen.fontsDirectory)
        controller = try EPUBNavigatorViewController(publication: publication.adapter.publication,
            initialLocation: try screen.initialLocator.map(ReadiumEpubAdapter.readiumLocator), config: configuration.readium(preferences: screen.preferences))
        super.init()
        controller.delegate = self
    }
    func go(to locator: EpubLocator, animated: Bool) async throws -> Bool {
        try Task.checkCancellation()
        return await controller.go(to: try ReadiumEpubAdapter.readiumLocator(locator), options: .init(animated: animated))
    }
    func goForward(animated: Bool) async throws -> Bool {
        try Task.checkCancellation(); return await controller.goForward(options: .init(animated: animated))
    }
    func goBackward(animated: Bool) async throws -> Bool {
        try Task.checkCancellation(); return await controller.goBackward(options: .init(animated: animated))
    }
    func submitPreferences(_ preferences: EpubReaderPreferences) {
        self.preferences = preferences
        controller.submitPreferences(preferences.toNavigatorPreferences())
        refreshSurface()
    }
    func evaluateScript(_ script: String) async throws -> String? {
        let result = await controller.evaluateJavaScript(script)
        try Task.checkCancellation()
        let value = try result.get()
        if value is NSNull { return nil }
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }
    func currentSelection() async throws -> ReaderTextSelection? {
        guard let selection = controller.currentSelection, let text = selection.locator.text.highlight else { return nil }
        return ReaderTextSelection(text: text, before: selection.locator.text.before ?? "", after: selection.locator.text.after ?? "",
            bounds: selection.frame.map { controller.view.convert($0, to: nil) })
    }
    func clearSelection() { controller.clearSelection() }
    func markNote(_ locator: EpubLocator, tint: AppRGBA) {
        guard let converted = try? ReadiumEpubAdapter.readiumLocator(locator) else { return }
        controller.apply(decorations: [.init(id: "note", locator: converted,
            style: .highlight(tint: UIColor(red: tint.red, green: tint.green, blue: tint.blue, alpha: tint.alpha)))], in: EpubNoteMarkGroup)
    }
    func unmarkNote() { controller.apply(decorations: [], in: EpubNoteMarkGroup) }
    func snapshot() async throws -> CGImage? {
        try Task.checkCancellation()
        guard let view = controller.viewIfLoaded, view.bounds.width > 0, view.bounds.height > 0 else { return nil }
        // Captures all visible spread WebViews in one coordinate system, including the frame insets.
        return UIGraphicsImageRenderer(bounds: view.bounds).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }.cgImage
    }
    func navigatorContentInset(_ navigator: VisualNavigator) -> UIEdgeInsets? {
        // The SwiftUI host already occupies the safe rectangle; do not apply the Island twice.
        let safe = screen?.safeArea ?? ReaderFrameInsets()
        return UIEdgeInsets(top: max(0, insets.top - safe.top), left: max(0, insets.leading - safe.leading),
            bottom: max(0, insets.bottom - safe.bottom), right: max(0, insets.trailing - safe.trailing))
    }
    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        generation += 1; let expected = generation
        locationTask?.cancel()
        guard let screen, screen.navigator === self else { return }
        locationTask = screen.perform { [weak self] in
            guard let self else { return }
            do { try await applySurface(); try await screen.curl.refreshColumns() }
            catch is CancellationError { throw CancellationError() }
            catch { try Task.checkCancellation(); screen.report(error) }
            let model = try ReadiumEpubAdapter.epubLocator(locator)
            let json = try await evaluateScript(Self.paginationScript)
            try Task.checkCancellation()
            guard expected == generation else { return }
            let page = json.flatMap { $0.data(using: .utf8) }.flatMap { try? JSONDecoder().decode(Page.self, from: $0) }
            let blank = preferences.layoutMode == .DoublePage
                ? try await evaluateScript(EpubSecondColumnBlankScript) : nil
            try Task.checkCancellation()
            guard expected == generation else { return }
            let resource = EpubResourcePage(pageIndex: page?.index ?? 0, totalPages: page?.total,
                isSecondColumnBlank: blank == "true" || blank == "1")
            let last = screen.publication?.model.readingOrderIndexOf(model) == (screen.publication?.model.readingOrder.count ?? 0) - 1
            continuation.yield(.init(locator: model, page: resource, isAtBookEnd: isEpubBookEnd(isLastResource: last,
                isScrollMode: preferences.layoutMode == .Scroll, pageIndex: resource.pageIndex, totalPages: resource.totalPages, scrolledToResourceEnd: page?.end)))
        }
    }
    func navigator(_ navigator: VisualNavigator, didTapAt point: CGPoint) {
        guard let screen, !screen.selection.isSelecting else { return }
        screen.perform { try await screen.tap(x: Float(point.x), width: Float(self.controller.view.bounds.width)) }
    }
    func navigator(_ navigator: VisualNavigator, shouldNavigateToLink link: ReadiumShared.Link) -> Bool {
        screen?.openLink(ReadiumEpubAdapter.epubLink(link)); return false
    }
    func navigator(_ navigator: Navigator, shouldNavigateToNoteAt link: ReadiumShared.Link, content: String, referrer: String?) -> Bool {
        screen?.openLink(ReadiumEpubAdapter.epubLink(link), noteContent: content); return false
    }
    func navigator(_ navigator: Navigator, presentExternalURL url: URL) {
        guard let screen else { return }
        screen.perform { _ = await openEpubExternalLink(url.absoluteString, opener: screen.urlOpener) }
    }
    func navigator(_ navigator: Navigator, presentError error: NavigatorError) { screen?.report(error) }
    func navigator(_ navigator: Navigator, didFailToLoadResourceAt href: RelativeURL, withError error: ReadError) {
        screen?.report(error); screen?.openingStatus = .Failed(.NotReadable)
    }
    func navigator(_ navigator: SelectableNavigator, canPerformAction action: EditingAction, for selection: Selection) -> Bool {
        action == EpubEditingActions.copy || (action == EpubEditingActions.translate
            && epubSelectionActions(translation: screen?.selectionTranslation).contains(.Translate))
    }
    func navigator(_ navigator: SelectableNavigator, shouldShowMenuForSelection selection: Selection) -> Bool {
        screen?.selection.selectionChanged(); return true
    }
    func navigator(_ navigator: EPUBNavigatorViewController, setupUserScripts userContentController: WKUserContentController) {
        userContentController.add(EpubWeakScriptHandler(self), name: "yabaiEpub")
        userContentController.addUserScript(WKUserScript(source: Self.bridgeScript + EpubSameFileLinksScript,
            injectionTime: .atDocumentEnd, forMainFrameOnly: false))
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let value = message.body as? [String: String], let screen else { return }
        switch value["kind"] {
        case "link":
            if let resource = currentLocation?.href, let anchor = value["anchor"], let link = epubSameFileLink(resource, anchor) { screen.openLink(link) }
        case "selected": screen.selection.selectionChanged()
        case "cleared": screen.selection.selectionCleared()
        case "down": screen.touched(true)
        case "up": screen.touched(false)
        default: break
        }
    }
    private func refreshSurface() {
        guard controller.isViewLoaded, controller.currentLocation != nil else { return }
        screen?.perform { [weak self] in try await self?.applySurface() }
    }
    private func applySurface() async throws {
        guard let screen, let publication = screen.publication?.model else { return }
        if let script = applyEpubViewportPadding(publication: publication,
            paddingPx: epubViewportSpacing(isLandscape: screen.landscape, isCompact: true).contentPaddingPx,
            textScale: preferences.navigatorPreferencesModel().fontSize ?? 1) {
            _ = try await evaluateScript(script)
            _ = try await evaluateScript(epubNativeTextScaleScript((preferences.navigatorPreferencesModel().fontSize ?? 1) * 100))
        }
    }
    private struct Page: Decodable { let index: Int; let total: Int; let end: Bool }
    private static let paginationScript = #"""
    (() => { const e = document.scrollingElement || document.documentElement;
      const w = Math.max(1, window.innerWidth);
      return JSON.stringify({index: Math.round(Math.abs(e.scrollLeft) / w),
        total: Math.max(1, Math.ceil(e.scrollWidth / w)), end: window.scrollY + window.innerHeight >= e.scrollHeight - 2}); })();
    """#
    private static let bridgeScript = #"""
    window.yabaiSameFileLinks = {onLink: anchor => window.webkit.messageHandlers.yabaiEpub.postMessage({kind:'link',anchor:anchor})};
    document.addEventListener('selectionchange', () => window.webkit.messageHandlers.yabaiEpub.postMessage({kind:window.getSelection().isCollapsed?'cleared':'selected'}));
    document.addEventListener('touchstart', () => window.webkit.messageHandlers.yabaiEpub.postMessage({kind:'down'}), {passive:true});
    ['touchend','touchcancel'].forEach(event => document.addEventListener(event, () => window.webkit.messageHandlers.yabaiEpub.postMessage({kind:'up'}), {passive:true}));
    """#
}

@MainActor private final class EpubWeakScriptHandler: NSObject, WKScriptMessageHandler {
    weak var target: ReadiumEpubNavigatorDriver?
    init(_ target: ReadiumEpubNavigatorDriver) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
@MainActor final class EpubNavigatorContainer: UIViewController {
    let driver: ReadiumEpubNavigatorDriver
    init(driver: ReadiumEpubNavigatorDriver) { self.driver = driver; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { return nil }
    override func viewDidLoad() {
        super.viewDidLoad()
        let child = driver.controller
        addChild(child); view.addSubview(child.view); child.didMove(toParent: self)
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); driver.controller.view.frame = view.bounds }
    @objc func translateSelection() {
        guard let screen = driver.screen, epubSelectionActions(translation: screen.selectionTranslation).contains(.Translate) else { return }
        screen.perform { try await screen.selection.translate() }
    }
    @objc func copySelection() {
        guard let screen = driver.screen else { return }
        screen.perform { [driver] in
            guard let selection = try await driver.currentSelection(),
                  await driver.controller.publication.rights.copy(text: selection.text) else { return }
            try Task.checkCancellation()
            try await screen.selection.copy { UIPasteboard.general.string = $0 }
        }
    }
    override func buildMenu(with builder: UIMenuBuilder) {
        super.buildMenu(with: builder)
        // Readium inserts custom actions before its asynchronous selection is known. Gate
        // Translate here too, so it cannot flash for an absent service or open-on-select.
        guard !epubSelectionActions(translation: driver.screen?.selectionTranslation).contains(.Translate) else { return }
        func filtered(_ elements: [UIMenuElement]) -> [UIMenuElement] {
            elements.compactMap { element in
                if let action = element as? UIAction, action.title == "Translate" { return nil }
                if let menu = element as? UIMenu { return menu.replacingChildren(filtered(menu.children)) }
                return element
            }
        }
        builder.replaceChildren(ofMenu: .standardEdit) { filtered($0) }
    }
}
struct EpubNavigatorRepresentable: UIViewControllerRepresentable {
    let driver: ReadiumEpubNavigatorDriver
    func makeUIViewController(context: Context) -> EpubNavigatorContainer { EpubNavigatorContainer(driver: driver) }
    func updateUIViewController(_ uiViewController: EpubNavigatorContainer, context: Context) {}
}
#endif
