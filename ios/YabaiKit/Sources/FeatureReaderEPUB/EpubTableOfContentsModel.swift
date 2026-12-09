import CoreModel
import FeatureReaderCore

extension EpubPublicationModel {
    func buildEpubBookProgress() -> EpubBookProgress {
        let count = positionsByReadingOrder.reduce(0) { $0 + $1.count }
        var metadata: ModelStringMap<EpubTocPositionMetadata> = [:]
        for positions in positionsByReadingOrder {
            guard let first = positions.first, let progression = first.locations.totalProgression else { continue }
            metadata[epubRemoveFragment(first.href)] = .init(progression: progression, position: first.locations.position)
        }
        let marks = tableOfContents.flatMap { $0.flattenEpubTocLinks() }.compactMap { link -> Double? in
            let locator = locatorFromLink(link)
            let href = epubRemoveFragment(locator?.href ?? link.href)
            return locator?.locations.totalProgression ?? metadata[href]?.progression
        }.toChapterMarks()
        let entries = buildEpubTocEntries(positionMetadataByHref: metadata)
        return EpubBookProgress(pageCount: count > 0 ? count : readingOrder.count, chapterMarks: marks, tocEntries: entries, resourcePositions: positionsByReadingOrder.toEpubResourcePositions())
    }
    private func buildEpubTocEntries(positionMetadataByHref: ModelStringMap<EpubTocPositionMetadata>) -> [EpubTocEntry] {
        tableOfContents.enumerated().flatMap {
            buildEpubTocEntries(link: $0.element, path: String($0.offset), depth: 0, positionMetadataByHref: positionMetadataByHref)
        }
    }
    private func buildEpubTocEntries(link: EpubLink, path: String, depth: Int, positionMetadataByHref: ModelStringMap<EpubTocPositionMetadata>) -> [EpubTocEntry] {
        let locator = locatorFromLink(link)
        let href = epubRemoveFragment(locator?.href ?? link.href)
        let metadata = positionMetadataByHref[href]
        let title = nonblank(link.title) ?? "Section \((path.split(separator: ".").last.flatMap { kotlinIntOrNull(String($0)) } ?? 0) + 1)"
        let entry = EpubTocEntry(id: "\(path):\(href):\(title)", title: title, depth: depth, href: href,
            progression: locator?.locations.totalProgression ?? metadata?.progression,
            position: locator?.locations.position ?? metadata?.position, link: link)
        return [entry] + link.children.enumerated().flatMap {
            buildEpubTocEntries(link: $0.element, path: "\(path).\($0.offset)", depth: depth + 1, positionMetadataByHref: positionMetadataByHref)
        }
    }
}
private extension EpubLink {
    func flattenEpubTocLinks() -> [EpubLink] { [self] + children.flatMap { $0.flattenEpubTocLinks() } }
}
private extension Array where Element == Double {
    func toChapterMarks() -> [Float] {
        Array<Float>(Set(map { Float(CoreModel.clamped($0, 0, 1)) }.filter { $0 > 0 && $0 < 1 })).sorted()
    }
}
extension Array where Element == EpubTocEntry {
    func currentEpubChapterTitle(currentProgress: Double, currentHref: String?) -> String? {
        epubTocChapterEntry(activeEpubTocEntry(currentProgress: currentProgress, currentHref: currentHref))?.title
    }
    func activeEpubTocEntry(currentProgress: Double, currentHref: String?) -> EpubTocEntry? {
        if let currentHref, let entry = last(where: { textEquals($0.href, currentHref) }) { return entry }
        let progress = CoreModel.clamped(currentProgress, 0, 1)
        var best: EpubTocEntry?
        for entry in self {
            guard let p = entry.progression, p <= progress + EpubTocProgressEpsilon else { continue }
            if best == nil || p > (best?.progression ?? 0) { best = entry }
        }
        return best
    }
    func epubTocChapterPosition(_ activeEntry: EpubTocEntry?) -> EpubTocChapterPosition? {
        guard let activeEntry, let activeIndex = firstIndex(where: { textEquals($0.id, activeEntry.id) }) else { return nil }
        let chapters = epubTocChapterIndices()
        guard let chapter = chapters.last(where: { $0 <= activeIndex }), activeIndex < epubTocSubtreeEnd(chapter, limit: count),
              let index = chapters.firstIndex(of: chapter) else { return nil }
        return .init(index: index + 1, count: chapters.count)
    }
    func epubReaderChapterPosition(currentProgress: Double, currentHref: String?) -> ReaderChapterPosition? {
        let active = activeEpubTocEntry(currentProgress: currentProgress, currentHref: currentHref)
        guard let position = epubTocChapterPosition(active) else { return nil }
        let starts = epubTocChapterIndices().map { self[$0].progression.map(Float.init) }
        let known = starts.compactMap { $0 }
        return ReaderChapterPosition(index: position.index, count: position.count, title: epubTocChapterEntry(active)?.title,
            starts: known.count == starts.count && zip(known, known.dropFirst()).allSatisfy { $0 < $1 } ? known : [])
    }
    func epubTocChapterEntry(_ activeEntry: EpubTocEntry?) -> EpubTocEntry? {
        guard let activeEntry else { return nil }
        guard let activeIndex = firstIndex(where: { textEquals($0.id, activeEntry.id) }),
            let chapter = epubTocChapterIndices().last(where: { $0 <= activeIndex }) else { return activeEntry }
        return activeIndex < epubTocSubtreeEnd(chapter, limit: count) ? self[chapter] : activeEntry
    }
    func epubTocEntryFraction(_ entry: EpubTocEntry, currentProgress: Double) -> Float? {
        guard let start = entry.progression, let index = firstIndex(where: { textEquals($0.id, entry.id) }) else { return nil }
        let end = dropFirst(index + 1).first { $0.depth <= entry.depth && ($0.progression ?? start) > start }?.progression ?? 1
        if end <= start { return nil }
        return Float(CoreModel.clamped((currentProgress - start) / (end - start), 0, 1))
    }
    func epubTocChapterIndices() -> [Int] {
        var start = 0, end = count, depth = 0
        while true {
            let level = (start..<end).filter { self[$0].depth == depth }
            let wrapper = level.first { index in
                let subtreeEnd = epubTocSubtreeEnd(index, limit: end)
                let children = ((index + 1)..<subtreeEnd).filter { self[$0].depth == depth + 1 }.count
                return children >= 2 && (subtreeEnd - index - 1) * 2 > end - start
            }
            guard let wrapper else { return level }
            end = epubTocSubtreeEnd(wrapper, limit: end)
            start = wrapper + 1
            depth += 1
        }
    }
    private func epubTocSubtreeEnd(_ index: Int, limit: Int) -> Int {
        ((index + 1)..<limit).first { self[$0].depth <= self[index].depth } ?? limit
    }
}
struct EpubTocChapterPosition: Hashable, Sendable { var index: Int; var count: Int }
struct EpubBookProgress: Hashable, Sendable {
    var pageCount: Int
    var chapterMarks: [Float]
    var tocEntries: [EpubTocEntry]
    var resourcePositions: [EpubResourcePositions] = []
}
struct EpubTocEntry: Hashable, Sendable {
    var id: String
    var title: String
    var depth: Int
    var href: String
    var progression: Double?
    var position: Int?
    var link: EpubLink
    func isEpubTocEntryFinished(_ activeEntry: EpubTocEntry?) -> Bool {
        guard let activeEntry, let active = activeEntry.progression, let own = progression else { return false }
        return !textEquals(id, activeEntry.id) && own < active
    }
    static func == (a: Self, b: Self) -> Bool {
        textEquals(a.id, b.id) && textEquals(a.title, b.title) && a.depth == b.depth && textEquals(a.href, b.href)
            && a.progression?.bitPattern == b.progression?.bitPattern && a.position == b.position && a.link == b.link
    }
    func hash(into h: inout Hasher) {
        h.combine(textKey(id)); h.combine(textKey(title)); h.combine(depth); h.combine(textKey(href))
        h.combine(progression?.bitPattern); h.combine(position); h.combine(link)
    }
}
private struct EpubTocPositionMetadata: Hashable, Sendable { var progression: Double; var position: Int? }
private let EpubTocProgressEpsilon = 0.0005
