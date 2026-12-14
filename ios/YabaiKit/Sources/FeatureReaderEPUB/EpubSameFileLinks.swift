import CoreModel

let EpubSameFileLinkBridgeName = "yabaiSameFileLinks"
final class EpubSameFileLinkBridge {
    private let resource: String
    private let callback: (EpubLink) -> Void
    init(resource: String, onLink: @escaping (EpubLink) -> Void) { self.resource = resource; callback = onLink }
    func onLink(_ anchor: String) { if let link = epubSameFileLink(resource, anchor) { callback(link) } }
}
func epubSameFileLink(_ resource: String, _ anchor: String) -> EpubLink? {
    guard literalPrefix(anchor, "#"), let fragment = epubFragment(anchor), !fragment.isEmpty else { return nil }
    return EpubLink(href: epubRemoveFragment(resource) + anchor)
}

let EpubSameFileLinksScript = #"""
(function() {
  if (window.__yabaiSameFileLinks || !window.yabaiSameFileLinks) return;
  window.__yabaiSameFileLinks = true;
  document.addEventListener('click', function(event) {
    if (event.defaultPrevented || !window.getSelection().isCollapsed) return;
    var link = event.target && event.target.closest && event.target.closest('a[href]');
    if (!link || typeof link.href !== 'string') return;
    var types = link.getAttributeNS('http://www.idpf.org/2007/ops', 'type') || link.getAttribute('epub:type') || '';
    if (/(^|\s)noteref(\s|$)/.test(types)) return;
    var target, here;
    try { target = new URL(link.href); here = new URL(location.href); } catch (e) { return; }
    if (target.hash.length < 2 || target.origin !== here.origin ||
        target.pathname !== here.pathname || target.search !== here.search) return;
    event.preventDefault();
    event.stopPropagation();
    window.yabaiSameFileLinks.onLink(target.hash);
  }, true);
})();
"""#
