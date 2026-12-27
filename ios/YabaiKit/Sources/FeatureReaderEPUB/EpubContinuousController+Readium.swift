import Foundation

@MainActor struct EpubScrollFailures {
    private(set) var errors: [Int: any Error] = [:]
    private(set) var presented = false

    mutating func record(_ error: any Error, at index: Int, current: Int, screen: EpubReaderScreenState) {
        errors[index] = error
        _ = showIfNeeded(at: current, screen: screen)
    }

    mutating func showIfNeeded(at index: Int, screen: EpubReaderScreenState) -> Bool {
        if presented { return true }
        guard let error = errors[index] else { return false }
        presented = true
        screen.navigator?.pagination.dispose()
        screen.report(error)
        screen.openingStatus = .Failed(.NotReadable)
        return true
    }

    // Without an extent the strip would stop before the failed chapter, or
    // wait forever for its measurement when restoring near a chapter end.
    func heights(_ measured: [Int: CGFloat], viewport: CGFloat) -> [Int: CGFloat] {
        var result = measured
        for index in errors.keys { result[index] = viewport }
        return result
    }
}

#if canImport(ReadiumNavigator)
@preconcurrency import ReadiumNavigator
@preconcurrency import ReadiumShared
import UIKit
import WebKit

/// One native pan and deceleration for the entire spine. A child navigator has a
/// one-link reading order, but keeps the original publication for links and rights.
/// Keep WebKit viewport sized even for a chapter many thousands of lines long.
@MainActor final class EpubContinuousController: UIViewController, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    /// Readium normally advances its own reading order for VoiceOver. Here that
    /// order has just one chapter, so route the action to the enclosing strip.
    @MainActor private final class ReadingScrollView: UIScrollView {
        weak var strip: EpubContinuousController?
        override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
            guard let strip else { return false }
            let forward: Bool
            switch direction {
            case .next, .down: forward = true
            case .previous, .up: forward = false
            case .left: forward = strip.driver?.effectiveReadingProgression != .RTL
            case .right: forward = strip.driver?.effectiveReadingProgression == .RTL
            @unknown default: return false
            }
            strip.driver?.screen?.readerTouched = true
            return strip.move(forward: forward, animated: false)
        }
    }

    @MainActor private final class Chapter {
        let navigator: EPUBNavigatorViewController
        let clip = UIView()
        weak var webView: WKWebView?
        var height: CGFloat?
        var fragmentTop: CGFloat?
        init(_ navigator: EPUBNavigatorViewController) { self.navigator = navigator }
    }

    private weak var driver: ReadiumEpubNavigatorDriver?
    private let publication: Publication
    private let model: EpubPublicationModel
    private var config: EPUBNavigatorViewController.Configuration
    private let scroll = ReadingScrollView()
    private let chapterStarts: Set<Int>
    private var edges = EpubScrollEdges(height: 0, safeArea: .init())
    // Store positions at the readable line below the Island, in document coordinates.
    private var readingY: CGFloat { scroll.contentOffset.y + edges.top }
    private var chapters: [Int: Chapter] = [:]
    private var failures = EpubScrollFailures()
    private var layout: EpubContinuousLayout?
    private var requestedWindow: ClosedRange<Int>?
    private var preloadScheduled = false
    private var target: Int
    private var destination: EpubLocator?
    private var initialTextOffset: Int?
    private var focused: Int?
    private var dragStartY: CGFloat?
    private var updating = false
    private var visible: EpubNavigatorLocation?
    private var lastReport: TimeInterval = 0
    private var activeScreen: EpubReaderScreenState? {
        guard let driver, driver.content === self, let screen = driver.screen, screen.navigator === driver else { return nil }
        return screen
    }
    private var currentChapter: Int {
        guard let layout else { return target }
        if let focused, let range = layout.sections[focused],
           range.lowerBound < readingY + layout.viewport, range.upperBound > readingY { return focused }
        return layout.index(at: readingY) ?? target
    }
    var viewportLocation: EpubNavigatorLocation? {
        guard !failures.presented, failures.errors[currentChapter] == nil,
              let event = layout?.location(at: readingY, in: model, focused: focused) else { return nil }
        if event.isAtBookEnd, failures.errors[model.readingOrder.count - 1] != nil {
            return .init(locator: event.locator, page: event.page, isAtBookEnd: false)
        }
        return event
    }
    var jumpPending: Bool { destination != nil }
    var location: EpubLocator? { destination ?? viewportLocation?.locator ?? visible?.locator }
    var active: EPUBNavigatorViewController? {
        guard let layout, let index = layout.index(at: readingY) else { return nil }
        return chapters[index]?.navigator
    }
    var selectionOwner: EPUBNavigatorViewController? { chapters.values.first { $0.navigator.currentSelection != nil }?.navigator }

    init(driver: ReadiumEpubNavigatorDriver, model: EpubPublicationModel, initial: EpubLocator?, textOffset: Int? = nil,
         config: EPUBNavigatorViewController.Configuration) {
        self.driver = driver
        self.model = model
        chapterStarts = model.scrollChapterStarts(entries: driver.screen?.bookProgress.tocEntries ?? [])
        publication = driver.controller.publication
        self.config = config
        self.config.disablePageTurnsWhileScrolling = true
        target = initial.flatMap(model.readingOrderIndexOf) ?? 0
        destination = initial
        initialTextOffset = textOffset
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { return nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        scroll.strip = self
        scroll.accessibilityTraits.insert(.causesPageTurn)
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsVerticalScrollIndicator = false
        scroll.bounces = false
        scroll.delegate = self
        let gapTap = UITapGestureRecognizer(target: self, action: #selector(tappedGap))
        gapTap.delegate = self
        scroll.addGestureRecognizer(gapTap)
        view.addSubview(scroll)
    }

    // Only the space between clips and the book ends lack a Readium tap handler.
    // Leave links, selection and the rest of the text to the child navigators.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        touch.view === scroll
    }

    @objc private func tappedGap() {
        guard let screen = driver?.screen, !screen.selection.isSelecting else { return }
        screen.toggleChrome()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let frame = view.bounds
        let next = EpubScrollEdges(height: frame.height, safeArea: driver?.screen?.safeArea ?? .init())
        guard frame.width > 0, frame.height > 0, frame != scroll.frame || next != edges else { return }
        let saved = location
        updating = true
        edges = next
        scroll.frame = frame
        updating = false
        reload(saved)
    }

    func rememberPassage() {
        guard let layout, let index = layout.index(at: readingY),
              let section = layout.sections[index], let chapter = chapters[index],
              let webView = chapter.webView else { return }
        let hidden = max(0, readingY - chapter.clip.frame.minY)
        let offset = readingY - section.lowerBound
        webView.evaluateJavaScript("window.yabaiRememberPassage?.(\(hidden), \(offset))", completionHandler: nil)
    }

    func submit(_ preferences: EPUBPreferences) {
        config.preferences = preferences
        for chapter in chapters.values { chapter.navigator.submitPreferences(preferences) }
    }

    func go(to locator: EpubLocator) -> Bool {
        guard let resolved = model.resolveEpubRestoredLocator(locator) else { return false }
        leaveInitialPassage()
        reload(resolved)
        return true
    }

    func move(forward: Bool, animated: Bool) -> Bool {
        guard let layout else { return false }
        let step = layout.viewport * (forward ? 0.9 : -0.9)
        let y = layout.clamp(readingY + step) - edges.top
        guard y != scroll.contentOffset.y else { return false }
        leaveInitialPassage()
        focused = nil
        scroll.setContentOffset(CGPoint(x: 0, y: y), animated: animated)
        if !animated { report() }
        return true
    }

    private func reload(_ locator: EpubLocator?) {
        layout = nil
        requestedWindow = nil
        target = locator.flatMap(model.readingOrderIndexOf) ?? 0
        destination = locator
        visible = nil
        dragStartY = nil
        focused = locator == nil ? nil : target
        scroll.setContentOffset(scroll.contentOffset, animated: false)
        for index in Array(chapters.keys) { remove(index) }
        guard scroll.bounds.height > 0, model.readingOrder.indices.contains(target) else { return }
        if let screen = activeScreen, failures.showIfNeeded(at: target, screen: screen) { return }
        load(target)
        load(target - 1)
        load(target + 1)
    }

    private func load(_ index: Int) {
        guard !failures.presented, failures.errors[index] == nil, chapters[index] == nil,
              publication.readingOrder.indices.contains(index), driver != nil else { return }
        do {
            let navigator = try EPUBNavigatorViewController(publication: publication, initialLocation: nil,
                readingOrder: [publication.readingOrder[index]], config: config)
            let chapter = Chapter(navigator)
            chapters[index] = chapter
            navigator.delegate = self
            chapter.clip.clipsToBounds = true
            chapter.clip.alpha = 0
            chapter.clip.frame = scroll.bounds
            scroll.addSubview(chapter.clip)
            addChild(navigator)
            navigator.view.frame = chapter.clip.bounds
            navigator.view.accessibilityTraits.remove(.causesPageTurn)
            chapter.clip.addSubview(navigator.view)
            navigator.didMove(toParent: self)
        } catch {
            failed(error, at: index)
        }
    }

    private func failed(_ error: any Error, at index: Int) {
        guard let screen = activeScreen else { return }
        let current = currentChapter
        failures.record(error, at: index, current: current, screen: screen)
        guard !failures.presented else { return }
        remove(index)
        rebuild()
    }

    private func remove(_ index: Int) {
        guard let chapter = chapters.removeValue(forKey: index) else { return }
        chapter.navigator.delegate = nil
        chapter.navigator.willMove(toParent: nil)
        chapter.navigator.view.removeFromSuperview()
        chapter.navigator.removeFromParent()
        chapter.clip.removeFromSuperview()
    }

    func script(for navigator: EPUBNavigatorViewController) -> String? {
        guard let index = chapters.first(where: { $0.value.navigator === navigator })?.key else { return nil }
        let textOffset = index == target ? initialTextOffset : nil
        let fragment = index == target ? destination?.locations.fragments.first ?? "" : ""
        guard let quoted = try? JSONEncoder().encode(fragment) else { return nil }
        // scrollHeight has a one-viewport floor. Use the actual body for short documents.
        return #"""
        (() => {
          const body = document.body || document.documentElement;
          const id = \#(String(decoding: quoted, as: UTF8.self));
          const firstLine = () => {
            let offset = \#(textOffset ?? -1);
            if (offset <= 0) return null;
            const walk = document.createTreeWalker(body, NodeFilter.SHOW_TEXT);
            for (let node; (node = walk.nextNode());) {
              if (offset < node.length) {
                const range = document.createRange();
                range.setStart(node, offset);
                range.collapse(true);
                return range;
              }
              offset -= node.length;
            }
            return null;
          };
          const initial = firstLine();
          let passage;
          window.yabaiRememberPassage = (hidden, offset) => {
            passage = null;
            // Keep a text range alive through font changes. Avoid anchoring the
            // chapter heading when the reader is still at the very top.
            if (offset < 1 || !document.caretRangeFromPoint) return;
            for (let dy = 6; dy <= 48; dy += 14) {
              const range = document.caretRangeFromPoint(innerWidth / 2, hidden + dy);
              if (!range || range.startContainer.nodeType !== Node.TEXT_NODE) continue;
              const rect = range.getBoundingClientRect();
              if (rect.height && Math.abs(rect.top - hidden) < 70) {
                passage = {range, dy:rect.top - hidden, offset};
                break;
              }
            }
          };
          const measure = () => {
            const rect = body.getBoundingClientRect();
            const bottom = rect.bottom + window.scrollY + (parseFloat(getComputedStyle(body).marginBottom) || 0);
            const full = (document.scrollingElement || document.documentElement).scrollHeight;
            const height = full > innerHeight + 1 ? full : Math.max(bottom, body.scrollHeight);
            const tag = id && (document.getElementById(id) || document.getElementsByName(id)[0]);
            const line = initial?.getBoundingClientRect();
            const top = tag ? tag.getBoundingClientRect().top + window.scrollY
              : line?.height ? line.top + window.scrollY - 6 : '';
            window.webkit.messageHandlers.yabaiEpub.postMessage({
              kind:'measure', height:String(height), width:String(innerWidth), anchor:String(top),
              oldOffset:passage ? String(passage.offset) : '',
              newOffset:passage ? String(passage.range.getBoundingClientRect().top + scrollY - passage.dy) : ''
            });
          };
          const observe = () => {
            new ResizeObserver(measure).observe(body);
            // Readium applies its initial .start asynchronously after the document loads.
            // Reassert the outer offset if that resets an already positioned chapter.
            window.addEventListener('scroll', () => {
              if (scrollY === 0) window.webkit.messageHandlers.yabaiEpub.postMessage({kind:'reset'});
            }, {passive:true});
            window.addEventListener('resize', measure);
            measure();
          };
          if (document.readyState === 'complete') observe();
          else window.addEventListener('load', observe, {once:true});
        })();
        """#
    }

    private func index(for webView: WKWebView) -> Int? {
        chapters.first { webView.isDescendant(of: $0.value.clip) }?.key
    }

    func source(of view: WKWebView) -> String? {
        index(for: view).map { model.readingOrder[$0].href }
    }

    func source(of navigator: Navigator) -> String? {
        guard let native = navigator as? EPUBNavigatorViewController,
              let index = chapters.first(where: { $0.value.navigator === native })?.key else { return nil }
        return model.readingOrder[index].href
    }

    func measure(_ values: [String: String], view: WKWebView) {
        guard let index = index(for: view), let chapter = chapters[index],
              let height = values["height"].flatMap(Double.init), height.isFinite, (0...1e9).contains(height),
              let width = values["width"].flatMap(Double.init), width.isFinite, width > 0 else { return }
        let scale = scroll.bounds.width / width
        guard scale.isFinite, scale <= 10 else { return }
        let measured = ceil(CGFloat(height) * scale)
        let fragment: CGFloat? = values["anchor"].flatMap(Double.init).flatMap {
            $0.isFinite ? max(0, CGFloat($0) * scale) : nil
        }
        var passage: CGFloat?
        if let section = layout?.sections[index], section.contains(readingY),
           let old = values["oldOffset"].flatMap(Double.init), let new = values["newOffset"].flatMap(Double.init),
           new.isFinite, abs(readingY - section.lowerBound - old) < 1 {
            passage = section.lowerBound + max(0, min(height, new)) * scale
        }
        // load, resize and ResizeObserver can all report the same geometry.
        // A text anchor can still move within an unchanged document after reflow.
        guard chapter.webView !== view || chapter.height != measured ||
                chapter.fragmentTop != fragment || passage != nil else { return }
        if chapter.webView !== view {
            chapter.webView = view
            view.scrollView.isScrollEnabled = false
        }
        chapter.height = measured
        chapter.fragmentTop = fragment
        rebuild(passage: passage)
    }

    /// Changes to earlier chapters must never change the visible text or reset a fling.
    /// The signed inset lets the loaded window grow backwards without rebasing the pan.
    private func rebuild(passage: CGFloat? = nil) {
        let old = layout
        let offset = readingY
        let anchor = old?.index(at: offset) ?? target
        let previous = old?.sections[anchor]
        let origin = previous?.lowerBound ?? 0
        let heights = failures.heights(chapters.compactMapValues(\.height), viewport: edges.viewport)
        guard let next = EpubContinuousLayout(heights: heights, anchor: anchor,
                origin: origin, viewport: edges.viewport, count: model.readingOrder.count, chapterStarts: chapterStarts),
              let section = next.sections[anchor] else { return }
        let extent = section.upperBound - origin
        var y: CGFloat
        if let previous {
            let scaled = offset < origin ? offset : origin + (offset - origin) / (previous.upperBound - origin) * extent
            let moving = scroll.isTracking || scroll.isDragging || scroll.isDecelerating
            y = moving ? offset : passage ?? (extent == previous.upperBound - origin ? offset : scaled)
        } else {
            y = chapters[target]?.fragmentTop ?? (destination?.locations.progression ?? 0) * extent
            y = min(y, extent - 1)
            // Wait for neighbours if the requested line is close to the chapter's end.
            // A temporary clamp to an earlier line would overwrite the saved location.
            if y + next.viewport > next.end, let last = next.sections.keys.max(), last + 1 < next.count {
                load(last + 1)
                return
            }
            if next.end - next.start < next.viewport, let first = next.sections.keys.min(), first > 0 {
                load(first - 1)
                return
            }
            destination = nil
        }
        layout = next
        updating = true
        let size = CGSize(width: scroll.bounds.width, height: max(0, next.end))
        let inset = UIEdgeInsets(top: edges.top - next.start, left: 0, bottom: min(0, next.end) + edges.bottom, right: 0)
        if scroll.contentSize != size { scroll.contentSize = size }
        if scroll.contentInset != inset { scroll.contentInset = inset }
        let clamped = next.clamp(y) - edges.top
        if abs(scroll.contentOffset.y - clamped) > 0.25 { scroll.contentOffset = CGPoint(x: 0, y: clamped) }
        updating = false
        render()
        report()
    }

    // Keep creation and teardown out of the pan callback. Recheck the live
    // window before each load so a reversal or jump supersedes queued work.
    private func schedulePreload() {
        guard !preloadScheduled else { return }
        preloadScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.preloadScheduled = false
            guard !self.failures.presented, let layout = self.layout else { return }
            var loaded = Set(self.chapters.keys)
            if !self.failures.errors.isEmpty, let window = layout.window(at: self.readingY) {
                loaded.formUnion(window.filter { self.failures.errors[$0] != nil })
            }
            guard let plan = layout.preload(at: self.readingY, loaded: loaded) else { return }
            if let index = plan.evict {
                self.remove(index)
                self.rebuild()
            }
            self.load(plan.load)
            if self.chapters[plan.load] != nil || self.failures.errors[plan.load] != nil { self.schedulePreload() }
        }
    }

    // Readium can reset a WebView to the document start after load. Its
    // location callbacks also echo our own scrolls. Only repair the sender.
    func restorePosition(of navigator: Navigator) {
        guard let native = navigator as? EPUBNavigatorViewController,
              let chapter = chapters.values.first(where: { $0.navigator === native }),
              let view = chapter.webView else { return }
        restorePosition(of: view)
    }

    func restorePosition(of view: WKWebView) {
        guard !updating, let index = index(for: view), let chapter = chapters[index],
              chapter.webView === view, let section = layout?.sections[index] else { return }
        position(chapter, in: section)
    }

    private func render() {
        guard !updating, let layout else { return }
        if !failures.errors.isEmpty, let screen = activeScreen {
            let current = currentChapter
            if failures.showIfNeeded(at: current, screen: screen) { return }
        }
        guard let window = layout.window(at: readingY) else { return }
        if requestedWindow != window {
            requestedWindow = window
            schedulePreload()
        }
        for (index, section) in layout.sections {
            guard let chapter = chapters[index] else { continue }
            position(chapter, in: section)
        }
    }

    private func position(_ chapter: Chapter, in section: Range<CGFloat>) {
        let height = section.upperBound - section.lowerBound
        let top = min(max(0, scroll.contentOffset.y - section.lowerBound), max(0, height - scroll.bounds.height))
        let frame = CGRect(x: 0, y: section.lowerBound + top, width: scroll.bounds.width,
                           height: min(height, scroll.bounds.height))
        if chapter.clip.frame != frame { chapter.clip.frame = frame }
        if chapter.clip.alpha == 0 { chapter.clip.alpha = 1 }
        if let inner = chapter.webView?.scrollView, abs(inner.contentOffset.y - top) > 0.25 {
            inner.contentOffset = CGPoint(x: inner.contentOffset.x, y: top)
        }
    }

    private func leaveInitialPassage() {
        initialTextOffset = nil
        driver?.pagination.movedFromPassage()
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        leaveInitialPassage()
        dragStartY = readingY
        driver?.screen?.hideChrome()
        driver?.screen?.touched(true)
    }
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !updating else { return }
        if let dragStartY, let layout {
            focused = layout.focusAfterDrag(focused, from: dragStartY, to: readingY)
        }
        render()
        if CACurrentMediaTime() - lastReport >= 0.15 { report() }
    }
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        driver?.screen?.touched(false)
        if !decelerate { report() }
    }
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { report() }
    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { report() }

    private func report() {
        guard let event = viewportLocation, event != visible else { return }
        lastReport = CACurrentMediaTime()
        if visible?.locator.href != event.locator.href {
            scroll.accessibilityIdentifier = EpubContinuousLayout.scrollIdentifier(event.locator, in: model)
        }
        visible = event
        driver?.reportContinuous(event, from: self)
    }

    func navigator(for locator: EpubLocator) -> EPUBNavigatorViewController? {
        model.readingOrderIndexOf(locator).flatMap { chapters[$0]?.navigator }
    }
    func clearMarks() {
        for chapter in chapters.values { chapter.navigator.apply(decorations: [], in: EpubNoteMarkGroup) }
    }
}

// Each child has its own reading order. Handle its load errors here before the
// book-wide delegate can dispose pagination. Keep the driver's other callbacks.
extension EpubContinuousController: EPUBNavigatorDelegate {
    func navigator(_ navigator: Navigator, didFailToLoadResourceAt href: RelativeURL, withError error: ReadError) {
        guard let native = navigator as? EPUBNavigatorViewController,
              let index = chapters.first(where: { $0.value.navigator === native })?.key else { return }
        failed(error, at: index)
    }
    func navigatorContentInset(_ navigator: VisualNavigator) -> UIEdgeInsets? {
        driver?.navigatorContentInset(navigator)
    }
    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        restorePosition(of: navigator)
    }
    func navigator(_ navigator: VisualNavigator, didTapAt point: CGPoint) {
        driver?.navigator(navigator, didTapAt: point)
    }
    func navigator(_ navigator: VisualNavigator, shouldNavigateToLink link: ReadiumShared.Link) -> Bool {
        driver?.navigator(navigator, shouldNavigateToLink: link) ?? false
    }
    func navigator(_ navigator: Navigator, shouldNavigateToNoteAt link: ReadiumShared.Link, content: String, referrer: String?) -> Bool {
        driver?.navigator(navigator, shouldNavigateToNoteAt: link, content: content, referrer: referrer) ?? false
    }
    func navigator(_ navigator: Navigator, presentExternalURL url: URL) {
        driver?.navigator(navigator, presentExternalURL: url)
    }
    func navigator(_ navigator: Navigator, presentError error: NavigatorError) {
        driver?.navigator(navigator, presentError: error)
    }
    func navigator(_ navigator: SelectableNavigator, canPerformAction action: EditingAction, for selection: Selection) -> Bool {
        driver?.navigator(navigator, canPerformAction: action, for: selection) ?? false
    }
    func navigator(_ navigator: SelectableNavigator, shouldShowMenuForSelection selection: Selection) -> Bool {
        driver?.navigator(navigator, shouldShowMenuForSelection: selection) ?? false
    }
    func navigator(_ navigator: EPUBNavigatorViewController, setupUserScripts userContentController: WKUserContentController) {
        driver?.navigator(navigator, setupUserScripts: userContentController)
    }
}
#endif
