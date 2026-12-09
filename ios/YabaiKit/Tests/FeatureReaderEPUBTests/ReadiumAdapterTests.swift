#if canImport(ReadiumShared)
import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import ReadiumShared
import ReadiumNavigator
@testable import FeatureReaderEPUB

struct EpubPublicationOpenerTest {
    private var item: ReadableItem { ReadableItem(id: "local:ferry", sourceType: .LOCAL, libraryId: "local:library", title: "Ferry Notes", format: .EPUB) }
    @Test("an imported file that is gone says so")
    func missingFile() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let state = try await openEpubPublication(cachesDirectory: directory, item: item, documentUri: directory.appendingPathComponent("nowhere/ferry.epub"))
        guard case .Error(let failure) = state else { Issue.record("Expected failure"); return }
        #expect(failure == .LocalFileGone)
    }
    @Test("a file Readium can't open isn't a book it can read")
    func notAnEpub() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("not-an-epub.epub")
        try Data("This is not a zip archive.".utf8).write(to: file)
        let state = try await openEpubPublication(cachesDirectory: directory, item: item, documentUri: file)
        guard case .Error(let failure) = state else { Issue.record("Expected failure"); return }
        #expect(failure == .NotReadable)
    }
}
@MainActor struct EpubReaderMissingFileTest {
    @Test("opening a book without its file and closing it leaves the stored progress alone")
    func missingFileKeepsProgress() async throws {
        let item = ReadableItem(id: "grimmory:item:7", sourceType: .GRIMMORY, libraryId: "grimmory:library:2", remoteId: "7", title: "Remote Book", format: .EPUB)
        let stored = ReaderProgressSnapshot(itemId: item.id, locatorType: .CFI, page: 40,
            cfi: #"{"href":"chapter-3.xhtml","type":"application/xhtml+xml","locations":{"position":40}}"#,
            percent: 0.4, syncState: .CLEAN, updatedAtEpochMillis: 100)
        var progress = stored
        var saveProgressCalls = 0
        // The format's screen is line 53. Drive its shared document/lifecycle boundaries
        // and the production flush predicate here; this does not assert SwiftUI wiring.
        let document = try await readerDocument(item: item, documentUri: nil, documentUriProvider: nil)
        #expect(document == .Failed(.ServerUnreachable(.GRIMMORY)))
        let lifecycle = ReaderSessionLifecycle(onStart: {}, onLeave: { _ in
            if shouldFlushEpubReaderProgress(navigatorShowedBook: false, restoreProgressSnapshot: stored, currentLocator: nil, currentPage: 40, currentProgress: 0.4) {
                saveProgressCalls += 1
                progress.syncState = .DIRTY
                progress.updatedAtEpochMillis = 200
            }
        }, onBack: {})
        lifecycle.appear()
        lifecycle.background()
        lifecycle.disappear()
        #expect(saveProgressCalls == 0)
        #expect(progress == stored)
    }
}
struct ReadiumAdapterTests {
    @Test("Added: locator JSON round trip through Readium Locator preserves extension locations")
    func addedLocatorRoundTrip() throws {
        let model = EpubLocator(href: "OEBPS/chapter.xhtml", mediaType: "application/xhtml+xml", title: "Chapter",
            locations: .init(fragments: ["p1"], progression: 0.25, position: 4, totalProgression: 0.5, otherLocations: ["readingOrderIndex": .number(2), "cssSelector": .string("#p1")]),
            text: .init(before: "before", highlight: "word", after: "after"))
        let readium = try ReadiumEpubAdapter.readiumLocator(model)
        #expect(try ReadiumEpubAdapter.epubLocator(readium) == model)
    }
    @Test("Added: preferences map to Readium Swift types and units")
    func addedPreferenceMapping() {
        let source = EpubReaderPreferences(typographyMode: .Custom, fontFamily: .IaWriterDuospace, fontSize: 1.25, lineHeight: 1.75, pageMargins: 1.5, paragraphSpacing: 0.8, paragraphIndent: 0, textAlign: .Justify, theme: .Sepia, layoutMode: .DoublePage)
        let values = source.toNavigatorPreferences()
        #expect(values.fontFamily == .iaWriterDuospace)
        #expect(values.fontSize == 1.25)
        #expect(values.lineHeight == 1.75)
        #expect(values.pageMargins == 1.5)
        #expect(values.paragraphSpacing == 0.8)
        #expect(values.paragraphIndent == 0)
        #expect(values.textAlign == .justify)
        #expect(values.scroll == false)
        #expect(values.columnCount == .two)
        #expect(values.spread == .always)
        #expect(values.publisherStyles == false)
        #expect(values.theme == .light)
        #expect(values.backgroundColor?.rawValue == 0xF2E6CC)
        #expect(values.textColor?.rawValue == 0x3B2E1C)
        let original = EpubReaderPreferences(typographyMode: .Original, theme: .Dusk).toNavigatorPreferences()
        #expect(original.publisherStyles == true)
        #expect(original.fontFamily == nil && original.fontSize == nil && original.lineHeight == nil)
        #expect(original.pageMargins == nil && original.paragraphSpacing == nil && original.paragraphIndent == nil && original.textAlign == nil)
        #expect(original.theme == .dark)
        #expect(EpubReaderTextAlign.Default.toReadiumTextAlign() == nil)
        #expect(EpubReaderTextAlign.Start.toReadiumTextAlign() == .start)
        for font in EpubReaderFontFamily.allCases { #expect(font.toReadiumFontFamily().rawValue == font.readiumName) }
    }
}
#endif
