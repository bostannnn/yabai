#if canImport(ReadiumShared)
import Foundation
@preconcurrency import ReadiumShared
@preconcurrency import ReadiumNavigator

/// Owns the live toolkit object. The screen retains this adapter as long as it uses the book.
/// Methods inherit the caller's isolation so the non-Sendable publication never changes actors.
final class ReadiumEpubAdapter {
    let publication: ReadiumShared.Publication
    private(set) var model: EpubPublicationModel
    private init(publication: ReadiumShared.Publication, model: EpubPublicationModel) {
        self.publication = publication
        self.model = model
    }
    nonisolated(nonsending) static func make(publication: ReadiumShared.Publication, progressions: [Double] = []) async throws -> ReadiumEpubAdapter {
        try Task.checkCancellation()
        let model = EpubPublicationModel(
            readingOrder: publication.readingOrder.map(epubLink),
            metadata: EpubMetadata(
                readingProgression: EpubReadingProgression(rawValue: publication.metadata.readingProgression.rawValue) ?? .AUTO,
                layout: publication.metadata.layout.flatMap { EpubLayout(rawValue: $0.rawValue) },
                languages: publication.metadata.languages))
        let adapter = ReadiumEpubAdapter(publication: publication, model: model)
        for progression in progressions { try await adapter.loadProgression(progression) }
        return adapter
    }

    nonisolated(nonsending) func prepareProgress() async throws -> EpubBookProgress {
        // EPUBPositionsService is an actor. In Paged it already holds the navigator's positions.
        let positions = try await publication.positionsByReadingOrder().get()
        try Task.checkCancellation()
        let (prepared, progress) = try await Self.prepare(model, manifest: publication.manifest, positions: positions)
        try Task.checkCancellation()
        model.positionsByReadingOrder = prepared.positionsByReadingOrder
        model.tableOfContents = prepared.tableOfContents
        model.linkLocators = prepared.linkLocators
        return progress
    }

    @concurrent private static func prepare(_ initial: EpubPublicationModel, manifest: ReadiumShared.Manifest,
        positions: [[ReadiumShared.Locator]]) async throws -> (EpubPublicationModel, EpubBookProgress) {
        var model = initial
        model.positionsByReadingOrder = try positions.map { group in
            try group.map { locator in
                try Task.checkCancellation()
                return try epubLocator(locator)
            }
        }
        // EPUBParser uses DefaultLocatorService, whose link lookup needs only the manifest.
        // Keep the live publication and its container on the reader's actor.
        let lookup = ReadiumShared.Publication(manifest: manifest)
        defer { lookup.close() }
        model.tableOfContents = manifest.tableOfContents.map(epubLink)
        var pending = Array(manifest.tableOfContents.reversed())
        while let link = pending.popLast() {
            try Task.checkCancellation()
            let locator = await lookup.locate(link)
            model.linkLocators.append(.init(link: epubLink(link), locator: try locator.map(epubLocator)))
            pending.append(contentsOf: link.children.reversed())
        }
        try Task.checkCancellation()
        return (model, model.buildEpubBookProgress())
    }
    /// Call before handing the model to toProgressionFallbackLocator/seek logic.
    nonisolated(nonsending) func loadProgression(_ progression: Double) async throws {
        let locator = await publication.locate(progression: progression)
        try Task.checkCancellation()
        model.progressionLocators.removeAll { $0.progression == progression }
        model.progressionLocators.append(.init(progression: progression, locator: try locator.map(Self.epubLocator)))
    }
    static func epubLink(_ link: ReadiumShared.Link) -> EpubLink {
        EpubLink(href: link.url().string, mediaType: link.mediaType?.string, title: link.title, children: link.children.map(epubLink))
    }
    static func readiumLink(_ link: EpubLink) -> ReadiumShared.Link {
        ReadiumShared.Link(href: link.href, mediaType: link.mediaType.flatMap { ReadiumShared.MediaType($0) }, title: link.title, children: link.children.map(readiumLink))
    }
    static func epubLocator(_ locator: ReadiumShared.Locator) throws -> EpubLocator {
        try JSONDecoder().decode(EpubLocator.self, from: locator.jsonData())
    }
    static func readiumLocator(_ locator: EpubLocator) throws -> ReadiumShared.Locator {
        let json = try ReadiumShared.JSONValue(jsonString: locator.jsonString())
        guard let result = try ReadiumShared.Locator(json: json, warnings: nil) else { throw EpubModelError.invalidJSON }
        return result
    }
    nonisolated(nonsending) func extractEpubFootnoteOrNull(_ link: EpubLink) async throws -> EpubFootnoteContent? {
        guard let fragment = epubFragment(link.href) else { return nil }
        let resource = publication.get(Self.readiumLink(link))
        let data = await resource?.read()
        try Task.checkCancellation()
        let html = (try? data?.get()).map { String(decoding: $0, as: UTF8.self) } ?? ""
        return extractEpubNoteText(html, targetId: fragment).map { EpubFootnoteContent(body: $0) }
    }
    func close() { publication.close() }
}
extension EpubReaderPreferences {
    func toNavigatorPreferences() -> EPUBPreferences {
        let values = navigatorPreferencesModel()
        return EPUBPreferences(backgroundColor: .init(rawValue: values.backgroundColor),
            columnCount: ColumnCount(rawValue: values.columnCount),
            // WebKit applies the text scale in epubNativeTextScaleScript. A second
            // multiplier on the root would turn 150% into 225% after reflow.
            fontFamily: values.fontFamily.map { FontFamily(rawValue: $0) }, fontSize: nil,
            lineHeight: values.lineHeight, pageMargins: values.pageMargins,
            paragraphIndent: values.paragraphIndent, paragraphSpacing: values.paragraphSpacing,
            publisherStyles: values.publisherStyles, scroll: values.scroll, spread: Spread(rawValue: values.spread),
            textAlign: values.textAlign.flatMap(TextAlignment.init(rawValue:)),
            textColor: .init(rawValue: values.textColor), theme: Theme(rawValue: values.theme))
    }
}
extension EpubReaderFontFamily {
    func toReadiumFontFamily() -> FontFamily { FontFamily(rawValue: readiumName) }
}
extension EpubReaderTextAlign {
    func toReadiumTextAlign() -> TextAlignment? { readiumName.flatMap(TextAlignment.init(rawValue:)) }
}
#endif
