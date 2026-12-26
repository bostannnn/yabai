import Foundation
import Observation

/// The host evaluates the returned script; fixed-layout books receive no padding command.
func applyEpubViewportPadding(publication: EpubPublicationModel, paddingPx: Int, textScale: Double) -> String? {
    publication.metadata.layout == .FIXED ? nil : buildEpubViewportPaddingScript(paddingPx, textScale: textScale)
}
func buildEpubViewportPaddingScript(_ paddingPx: Int, textScale: Double = 1) -> String {
    let clampedPaddingPx = max(paddingPx, 0)
    let lineLength = epubFormatDecimal(EpubLineLengthRem * max(textScale, 1), places: 2, locale: Locale(identifier: "en_US_POSIX")) + "rem"
    return viewportScript(clampedPaddingPx: clampedPaddingPx, lineLength: lineLength)
}
let EpubLineLengthRem = 40.0
@MainActor @Observable final class EpubNavigatorResumePoint {
    private var removedNavigatorLocator: EpubLocator?
    func startLocator(_ initialLocator: EpubLocator?) -> EpubLocator? { removedNavigatorLocator ?? initialLocator }
    func onNavigatorRemoved(_ locator: EpubLocator) { removedNavigatorLocator = locator }
}
extension EpubPublicationModel {
    /// A fixed spread's locator is its leading page. Its trailing page can be the end.
    func fixedSpread(_ locator: EpubLocator, visibleHrefs: [String]) -> EpubNavigatorLocation? {
        guard metadata.layout == .FIXED, let first = visibleHrefs.first, let last = visibleHrefs.last,
              isSameEpubResource(first, locator.href), let final = readingOrder.last else { return nil }
        return .init(locator: locator, page: .init(pageIndex: 0, totalPages: 1),
                     isAtBookEnd: isSameEpubResource(last, final.href))
    }
}

func isEpubBookEnd(isLastResource: Bool, isScrollMode: Bool, pageIndex: Int, totalPages: Int?, scrolledToResourceEnd: Bool?) -> Bool {
    guard isLastResource else { return false }
    if isScrollMode { return scrolledToResourceEnd == true }
    guard let totalPages else { return false }
    return totalPages > 0 && pageIndex >= totalPages - 1
}

let EpubScrolledToResourceEndScript = #"""
(function() {
  var element = document.scrollingElement || document.documentElement;
  return window.scrollY + window.innerHeight >= element.scrollHeight - 2;
})();
"""#

private func viewportScript(clampedPaddingPx: Int, lineLength: String) -> String {
    #"""
    (function() {
      var padding = '\#(clampedPaddingPx)px';
      var root = document.documentElement;
      var body = document.body;
      if (!root || !body) return 'missing-root';
      root.style.boxSizing = 'border-box';
      body.style.boxSizing = 'border-box';
      body.style.paddingTop = padding;
      body.style.paddingBottom = padding;
      root.style.setProperty('--RS__maxLineLength', '\#(lineLength)', 'important');
      body.style.setProperty('--RS__maxLineLength', '\#(lineLength)', 'important');
      return padding;
    })();
    """#
}

/// Readium injects its default stylesheet only for resources without author CSS.
/// Keep this override reversible for every loaded page, including adjacent chapters.
func epubFallbackHeadingScript(custom: Bool, singlePage: Bool) -> String {
    let style = custom ? """
      if (!document.querySelector('link[href$="ReadiumCSS-default.css"]')) return;
      const style = document.createElementNS(document.documentElement.namespaceURI, 'style');
      style.setAttribute('data-yabai-headings', '');
      style.textContent = `
        body :is(h1,h2,h3,h4,h5,h6):not([style]) { font-family: inherit; }
        \(singlePage ? """
        /* Readium's advanced-mode h2 scale is also !important. */
        :root body h2:not([style]) {
          font-size: 1.87em !important; font-weight: 800; line-height: 1.13;
          margin-block: .5em .8em; letter-spacing: -.03em; overflow-wrap: anywhere;
        }
        """ : "")
      `;
      document.head.appendChild(style);
    """ : ""
    return """
    (() => {
      document.querySelector('style[data-yabai-headings]')?.remove();
      \(style)
    })();
    """
}

/// Android uses WebView.textZoom without replacing the publisher's root font size.
/// Readium Swift always emits a --USER__fontSize rule. Remove only that toolkit rule,
/// preserve the publisher's CSS, and use WebKit's text-only scaling instead.
func epubNativeTextScaleScript(_ percent: Double) -> String {
    #"""
    (() => {
      function clean(rules) {
        for (const rule of rules) {
          if (rule.style && rule.style.getPropertyValue('font-size').includes('--USER__fontSize'))
            rule.style.removeProperty('font-size');
          if (rule.cssRules) clean(rule.cssRules);
        }
      }
      for (const sheet of document.styleSheets) {
        if (sheet.href && sheet.href.includes('ReadiumCSS')) { try { clean(sheet.cssRules); } catch (_) {} }
      }
      document.documentElement.style.setProperty('-webkit-text-size-adjust', '\#(percent)%', 'important');
    })();
    """#
}
