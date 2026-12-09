import CoreModel
import FeatureReaderCore

extension EpubPublicationModel {
    func resolveEpubRestoredLocator(_ locator: EpubLocator) -> EpubLocator? {
        guard let resource = readingOrder.epubResourceFor(locator.href) else { return nil }
        let anchor = epubFragment(locator.href)
        return locator.copy {
            $0.href = resource.href
            $0.mediaType = resource.mediaType ?? locator.mediaType
            $0.locations.fragments = (anchor.map { [$0] } ?? []) + locator.locations.fragments.filter { fragment in
                anchor.map { !textEquals(fragment, $0) } ?? true
            }
        }
    }
}
private extension Array where Element == EpubLink {
    func epubResourceFor(_ href: String) -> EpubLink? {
        guard let path = epubResourcePath(href) else { return nil }
        if let exact = first(where: { epubResourcePath($0.href).map { textEquals($0, path) } ?? false }) { return exact }
        let matches = filter { link in
            guard let candidate = epubResourcePath(link.href) else { return false }
            return candidate.utf16.suffix(path.utf16.count + 1).elementsEqual(("/" + path).utf16)
                || path.utf16.suffix(candidate.utf16.count + 1).elementsEqual(("/" + candidate).utf16)
        }
        return matches.count == 1 ? matches.first : nil
    }
}
extension ReaderProgressSnapshot {
    func toReadingOrderStartLocator(_ publication: EpubPublicationModel) -> EpubLocator? {
        guard locatorType == .PAGE, !isFinished, let page, publication.readingOrder.indices.contains(page) else { return nil }
        return publication.locatorFromLink(publication.readingOrder[page])
    }
    func toProgressionFallbackLocator(_ publication: EpubPublicationModel) -> EpubLocator? {
        guard let percent else { return nil }
        return publication.locateProgression(clamped(percent, 0, 1))
    }
}
