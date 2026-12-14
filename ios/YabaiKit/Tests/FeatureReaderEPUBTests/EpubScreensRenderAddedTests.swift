import CoreModel
import FeatureReaderCore
import Foundation
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureReaderEPUB

@MainActor struct EpubScreensRenderAddedTests {
    @Test("Added: font declaration table matches the Android files, styles and weights")
    func addedFontTable() {
        let expected = ["literata/Literata", "source-serif-4/SourceSerif4", "libre-baskerville/LibreBaskerville", "crimson-pro/CrimsonPro", "cormorant-garamond/CormorantGaramond", "merriweather/Merriweather"]
        #expect(EpubBundledFontDeclarations.count == 7)
        for (entry, path) in zip(EpubBundledFontDeclarations.prefix(6), expected) {
            #expect(entry.alternate == "serif")
            #expect(entry.faces == [.init(file: path + "-Variable.ttf", italic: false, weight: 200...900),
                                   .init(file: path + "-Italic-Variable.ttf", italic: true, weight: 200...900)])
        }
        let atkinson = EpubBundledFontDeclarations.last
        #expect(atkinson?.faces.map(\.weight) == [400...400, 400...400, 700...700, 700...700])
        #expect(atkinson?.faces.map(\.italic) == [false, true, false, true])
        #expect(atkinson?.faces.map(\.file) == ["Regular", "Italic", "Bold", "BoldItalic"].map { "atkinson-hyperlegible/AtkinsonHyperlegible-\($0).ttf" })
        #expect(EpubNavigatorConfiguration().fonts.isEmpty)
        #expect(EpubNavigatorConfiguration(fontsDirectory: URL(fileURLWithPath: "/fonts")).fonts.count == 7)
        #expect(EpubFontPreview.font(.Literata, directory: nil, size: 16) == nil)
        #if canImport(ReadiumNavigator)
        #expect(EpubNavigatorConfiguration().readium(preferences: .init()).fontFamilyDeclarations.isEmpty)
        #expect(EpubNavigatorConfiguration(fontsDirectory: URL(fileURLWithPath: "/fonts")).readium(preferences: .init()).fontFamilyDeclarations.count == 7)
        #endif
    }
    @Test("Added: ImageRenderer renders page frame labels in LTR and RTL", arguments: [false, true])
    func addedFrameRender(_ rtl: Bool) throws {
        let book = EpubFakePublication()
        book.model.metadata.readingProgression = rtl ? .RTL : .LTR
        let image = ImageRenderer(content: EpubPageFrameLabels(publication: book.model, bookTitle: "Book",
            progress: book.model.buildEpubBookProgress(), location: .init(currentHref: "chapter.xhtml", currentProgress: 0.2,
                currentPage: 3, pageCount: 10, secondSpreadPage: 4, resourcePage: .init(pageIndex: 2, totalPages: 9)),
            layoutMode: .DoublePage, pageColor: .Paper, stripHeight: 40, sideStrip: 0).frame(width: 852, height: 393))
        let rendered = try #require(image.cgImage)
        #expect(rendered.width == 852 && rendered.height == 393)
        #expect(hasPaint(rendered))
    }
    @Test("Added: ImageRenderer renders the footnote card")
    func addedFootnoteRender() throws {
        let renderer = ImageRenderer(content: EpubFootnoteCard(footnote: .init(body: "12. A short footnote from the book.", endnoteLink: .init(href: "notes.xhtml#n12")),
            pageColor: .Sepia, type: .init(fontFamily: .Serif, fontSize: 1.25, lineHeight: 1.5), fontsDirectory: nil,
            onDismiss: {}, onGoToNote: { _ in }).frame(width: 393, height: 852))
        let image = try #require(renderer.cgImage)
        #expect(image.width == 393 && image.height == 852)
        #expect(hasPaint(image))
    }
    private func hasPaint(_ image: CGImage) -> Bool {
        guard let data = image.dataProvider?.data, let bytes = CFDataGetBytePtr(data) else { return false }
        return (0..<CFDataGetLength(data)).contains { bytes[$0] != 0 }
    }
}
