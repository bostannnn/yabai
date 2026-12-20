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
    private(set) var controller: EPUBNavigatorViewController
    private var continuous: EpubContinuousController?
    weak var container: EpubNavigatorContainer?
    var content: UIViewController { continuous ?? (controller as UIViewController) }
    weak var screen: EpubReaderScreenState?
    let pagination = EpubPagination()
    private var lastPaginated: Bool?
    private var locationTask: Task<Void, any Error>?
    private var preferences: EpubReaderPreferences
    // Readium keeps neighbouring resources loaded across font changes.
    // A preference change must reach those documents before the next turn.
    private let surfaces = NSHashTable<WKWebView>.weakObjects()
    private var installedStyle: String?
    private var styleRevision = 0
    var insets = ReaderFrameInsets() {
        didSet {
            if insets != oldValue { content.viewIfLoaded?.setNeedsLayout() }
            refreshSurface()
        }
    }
    var visibleScrollLocation: EpubNavigatorLocation? { continuous?.viewportLocation }
    var scrollJumpPending: Bool { continuous?.jumpPending == true }
    var paginated: Bool {
        continuous == nil && controller.publication.metadata.layout != .fixed && !controller.settings.scroll
    }
    var currentLocation: EpubLocator? {
        if let continuous { return continuous.location }
        if paginated, let visible = pagination.visible { return visible.locator }
        return controller.currentLocation.flatMap { try? ReadiumEpubAdapter.epubLocator($0) }
    }
    var effectiveReadingProgression: EpubReadingProgression { controller.settings.readingProgression == .rtl ? .RTL : .LTR }
    init(publication: EpubReadiumPublication, screen: EpubReaderScreenState) throws {
        self.screen = screen; preferences = screen.preferences
        let configuration = EpubNavigatorConfiguration(pageGutterPx: screen.sideStrip > 0 ? EpubSpreadPageGutterPx : nil, fontsDirectory: screen.fontsDirectory)
        controller = try EPUBNavigatorViewController(publication: publication.adapter.publication,
            initialLocation: try screen.initialLocator.map(ReadiumEpubAdapter.readiumLocator), config: configuration.readium(preferences: screen.preferences))
        super.init()
        controller.delegate = self
    }
    func jump(to locator: EpubLocator, animated: Bool) async throws -> Bool {
        try Task.checkCancellation()
        if let continuous { return continuous.go(to: locator) }
        let target = try ReadiumEpubAdapter.readiumLocator(locator)
        return await controller.go(to: target, options: .init(animated: animated))
    }
    func turn(_ direction: PageCurlTarget, animated: Bool) async throws -> Bool {
        try Task.checkCancellation()
        if let continuous { return continuous.move(forward: direction == .Next, animated: animated) }
        switch direction {
        case .Next: return await controller.goForward(options: .init(animated: animated))
        case .Previous: return await controller.goBackward(options: .init(animated: animated))
        }
    }
    func submitPreferences(_ preferences: EpubReaderPreferences) {
        let saved = currentLocation ?? screen?.currentLocator ?? screen?.initialLocator
        let changed = self.preferences != preferences
        if changed { continuous?.rememberPassage() }
        self.preferences = preferences
        refreshSurface()
        guard let screen, let model = screen.publication?.model else { return }
        let scroll = preferences.layoutMode == .Scroll && model.metadata.layout != .FIXED
            && !controller.settings.verticalText && !model.readingOrder.isEmpty
        if scroll == (continuous != nil) {
            if let continuous {
                if changed { continuous.submit(preferences.toNavigatorPreferences()) }
            } else {
                controller.submitPreferences(preferences.toNavigatorPreferences())
            }
            return
        }
        locationTask?.cancel()
        pagination.relayout()
        lastPaginated = nil
        let config = EpubNavigatorConfiguration(pageGutterPx: screen.sideStrip > 0 ? EpubSpreadPageGutterPx : nil,
            fontsDirectory: screen.fontsDirectory).readium(preferences: preferences)
        if scroll {
            // Release the paginated WebViews when switching modes. Keep only the
            // unloaded publication/configuration owner beside the visible strip.
            if controller.isViewLoaded {
                do {
                    let unloaded = try EPUBNavigatorViewController(publication: controller.publication,
                        initialLocation: nil, config: config)
                    controller.delegate = nil
                    controller = unloaded
                } catch { screen.report(error); return }
            }
            controller.delegate = nil
            continuous = EpubContinuousController(driver: self, model: model, initial: saved, config: config)
        } else {
            do {
                controller = try EPUBNavigatorViewController(publication: controller.publication,
                    initialLocation: try saved.map(ReadiumEpubAdapter.readiumLocator), config: config)
                controller.delegate = self
                continuous = nil
            } catch { screen.report(error); return }
        }
        container?.install()
    }

    func reportContinuous(_ event: EpubNavigatorLocation, from source: EpubContinuousController) {
        guard continuous === source, screen?.navigator === self else { return }
        do { try pagination.receive(event, paginated: false) }
        catch { screen?.report(error) }
    }
    func evaluateScript(_ script: String) async throws -> String? {
        let result = await (continuous?.active ?? controller).evaluateJavaScript(script)
        try Task.checkCancellation()
        let value = try result.get()
        if value is NSNull { return nil }
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }
    func currentSelection() async throws -> ReaderTextSelection? {
        let controller = continuous?.selectionOwner ?? self.controller
        guard let selection = controller.currentSelection, let text = selection.locator.text.highlight else { return nil }
        return ReaderTextSelection(text: text, before: selection.locator.text.before ?? "", after: selection.locator.text.after ?? "",
            bounds: selection.frame.map { controller.view.convert($0, to: nil) })
    }
    func clearSelection() { (continuous?.selectionOwner ?? controller).clearSelection() }
    func markNote(_ locator: EpubLocator, tint: AppRGBA) {
        guard let converted = try? ReadiumEpubAdapter.readiumLocator(locator) else { return }
        (continuous?.navigator(for: locator) ?? controller).apply(decorations: [.init(id: "note", locator: converted,
            style: .highlight(tint: UIColor(red: tint.red, green: tint.green, blue: tint.blue, alpha: tint.alpha)))], in: EpubNoteMarkGroup)
    }
    func unmarkNote() {
        if let continuous { continuous.clearMarks() }
        else { controller.apply(decorations: [], in: EpubNoteMarkGroup) }
    }
    func snapshot() async throws -> CGImage? {
        try Task.checkCancellation()
        guard let view = controller.viewIfLoaded, view.bounds.width > 0, view.bounds.height > 0 else { return nil }
        // Captures all visible spread WebViews in one coordinate system, including the frame insets.
        return UIGraphicsImageRenderer(bounds: view.bounds).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }.cgImage
    }
    func navigatorContentInset(_ navigator: VisualNavigator) -> UIEdgeInsets? {
        continuous == nil ? frameInsets : .zero
    }
    var frameInsets: UIEdgeInsets {
        // The SwiftUI host already occupies the safe rectangle; do not apply the Island twice.
        let safe = screen?.safeArea ?? ReaderFrameInsets()
        return UIEdgeInsets(top: max(0, insets.top - safe.top), left: max(0, insets.leading - safe.leading),
            bottom: max(0, insets.bottom - safe.bottom), right: max(0, insets.trailing - safe.trailing))
    }
    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        if let continuous { continuous.restorePosition(of: navigator); return }
        guard (navigator as? EPUBNavigatorViewController) === controller else { return }
        scheduleLocation()
    }
    func navigator(_ navigator: any ViewportObservingNavigator, viewportDidChange viewport: NavigatorViewport?) {
        guard continuous == nil, (navigator as? EPUBNavigatorViewController) === controller else { return }
        // A 0...0 placeholder and a real first page can have identical locators.
        // Readium de-duplicates those locators, but still publishes the new range.
        scheduleLocation()
    }
    func measuredLocation() -> EpubNavigatorLocation? {
        guard paginated, let publication = screen?.publication?.model,
              let native = controller.currentLocation, let locator = try? ReadiumEpubAdapter.epubLocator(native),
              // Readium starts `currentLocation` as the initial locator it was given (no position) until it has
              // measured the loaded resource; only a computed location may open the book or move the label.
              locator.locations.position != nil,
              let resource = controller.viewport?.resources.first,
              isSameEpubResource(resource.href.string, locator.href) else { return nil }
        return .measured(locator, range: resource.progression, width: Double(controller.viewIfLoaded?.bounds.width ?? 0),
            publication: publication)
    }
    private func probe(_ script: String) async throws -> String? {
        do { return try await evaluateScript(script) }
        catch is CancellationError { throw CancellationError() }
        catch { try Task.checkCancellation(); screen?.report(error); return nil }
    }
    private func scheduleLocation() {
        locationTask?.cancel()
        guard let screen, screen.navigator === self else { return }
        locationTask = screen.perform { [weak self] in
            guard let self, screen.navigator === self, let publication = screen.publication?.model,
                  let native = controller.currentLocation else { return }
            if let lastPaginated, lastPaginated != paginated { pagination.relayout() }
            lastPaginated = paginated
            let generation = pagination.layoutGeneration
            if paginated {
                guard let event = measuredLocation() else { return }
                var blank: String?
                if preferences.layoutMode == .DoublePage, controller.viewport?.resources.first?.progression.upperBound == 1 {
                    pagination.awaitingProbe(event)
                    blank = try await probe(EpubSecondColumnBlankScript)
                }
                try Task.checkCancellation()
                guard generation == pagination.layoutGeneration, paginated else { return }
                var page = event.page
                page.isSecondColumnBlank = blank == "true" || blank == "1"
                try pagination.receive(.init(locator: event.locator, page: page, isAtBookEnd: event.isAtBookEnd))
            } else {
                let locator = try ReadiumEpubAdapter.epubLocator(native)
                let scroll = controller.settings.scroll
                let last = publication.readingOrderIndexOf(locator) == publication.readingOrder.count - 1
                let json = try await probe(Self.paginationScript)
                try Task.checkCancellation()
                guard generation == pagination.layoutGeneration, !paginated else { return }
                let metrics = json.flatMap { try? JSONDecoder().decode(Page.self, from: Data($0.utf8)) }
                let page = EpubResourcePage(pageIndex: metrics?.index ?? 0, totalPages: metrics?.total)
                try pagination.receive(.init(locator: locator, page: page, isAtBookEnd: isEpubBookEnd(
                    isLastResource: last, isScrollMode: scroll, pageIndex: page.pageIndex,
                    totalPages: page.totalPages, scrolledToResourceEnd: metrics?.end)), paginated: false)
            }
            if screen.curl.enabled { try await screen.curl.refreshColumns() }
        }
    }
    func navigator(_ navigator: VisualNavigator, didTapAt point: CGPoint) {
        guard let screen, !screen.selection.isSelecting else { return }
        screen.perform { try await screen.tap(x: Float(point.x), width: Float(self.content.view.bounds.width)) }
    }
    func navigator(_ navigator: VisualNavigator, shouldNavigateToLink link: ReadiumShared.Link) -> Bool {
        screen?.openLink(ReadiumEpubAdapter.epubLink(link), sourceHref: continuous?.source(of: navigator))
        return false
    }
    func navigator(_ navigator: Navigator, shouldNavigateToNoteAt link: ReadiumShared.Link, content: String, referrer: String?) -> Bool {
        screen?.openLink(ReadiumEpubAdapter.epubLink(link), noteContent: content, sourceHref: continuous?.source(of: navigator))
        return false
    }
    func navigator(_ navigator: Navigator, presentExternalURL url: URL) {
        guard let screen else { return }
        screen.perform { _ = await openEpubExternalLink(url.absoluteString, opener: screen.urlOpener) }
    }
    func navigator(_ navigator: Navigator, presentError error: NavigatorError) { screen?.report(error) }
    func navigator(_ navigator: Navigator, didFailToLoadResourceAt href: RelativeURL, withError error: ReadError) {
        if let continuous {
            guard continuous.source(of: navigator) != nil else { return }
        } else if (navigator as? EPUBNavigatorViewController) !== controller { return }
        pagination.dispose()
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
        // Lay out every resource, including preloads, before Readium restores
        // its progression. Reflowing in locationDidChange invalidates the locator.
        if let script = installedStyle {
            let ready = "window.webkit.messageHandlers.yabaiEpub.postMessage({kind:'surface',revision:'\(styleRevision)'});"
            userContentController.addUserScript(WKUserScript(source: script + "\n" + ready,
                injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        if let script = continuous?.script(for: navigator) {
            userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        userContentController.add(EpubWeakScriptHandler(self), name: "yabaiEpub")
        userContentController.addUserScript(WKUserScript(source: Self.bridgeScript + EpubSameFileLinksScript,
            injectionTime: .atDocumentEnd, forMainFrameOnly: false))
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let value = message.body as? [String: String], let screen else { return }
        switch value["kind"] {
        case "reset":
            if message.frameInfo.isMainFrame, let view = message.webView { continuous?.restorePosition(of: view) }
        case "measure":
            guard message.frameInfo.isMainFrame, let view = message.webView else { return }
            continuous?.measure(value, view: view)
        case "surface":
            guard message.frameInfo.isMainFrame, let view = message.webView else { return }
            surfaces.add(view)
            // The font or orientation may have changed during the load.
            if value["revision"] != String(styleRevision), let installedStyle {
                apply(installedStyle, to: view)
            }
        case "link":
            if let resource = message.webView.flatMap({ continuous?.source(of: $0) }) ?? currentLocation?.href, let anchor = value["anchor"], let link = epubSameFileLink(resource, anchor) {
                screen.openLink(link, sourceHref: resource)
            }
        case "selected": screen.selection.selectionChanged()
        case "cleared": screen.selection.selectionCleared()
        case "down": screen.touched(true)
        case "up": screen.touched(false)
        default: break
        }
    }
    private func refreshSurface() {
        guard let script = surfaceScript, script != installedStyle else { return }
        installedStyle = script
        styleRevision &+= 1
        for view in surfaces.allObjects { apply(script, to: view) }
    }
    private func apply(_ script: String, to view: WKWebView) {
        view.evaluateJavaScript(script) { [weak screen] _, error in
            if let error { screen?.report(error) }
        }
    }
    private var surfaceScript: String? {
        let scale = preferences.navigatorPreferencesModel().fontSize ?? 1
        guard let screen, let publication = screen.publication?.model,
              let padding = applyEpubViewportPadding(publication: publication,
                paddingPx: epubViewportSpacing(isLandscape: screen.landscape, isCompact: true).contentPaddingPx,
                textScale: scale) else { return nil }
        return padding + "\n" + epubNativeTextScaleScript(scale * 100)
    }
    // Scroll (including VoiceOver) and fixed layout have no paginated column range.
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
        driver.container = self
        install()
    }
    func install() {
        for child in children {
            child.willMove(toParent: nil)
            child.view.removeFromSuperview()
            child.removeFromParent()
        }
        let child = driver.content
        addChild(child)
        child.view.frame = view.bounds
        view.addSubview(child.view)
        child.didMove(toParent: self)
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); driver.content.view.frame = view.bounds }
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
