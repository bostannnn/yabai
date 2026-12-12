import AppCore
import CoreModel
@testable import FeatureReaderComics
import Foundation
import Testing

struct DownloadedRemoteComicPageSourceTest {
  private func checkFallback(_ f: ComicFixture) async throws {
    try await f.zip([("003.jpg", Data([3])), ("001.jpg", Data([1]))])
    let emissions = try await f.pages()
    #expect(emissions.count == 2)
    #expect(emissions.first?.count == 5)
    #expect(emissions.last?.map(\.id) == ["001.jpg", "003.jpg"])
  }

  @Test("observe pages replaces catalog fallback with downloaded archive entries")
  func replacesFallback() async throws {
    let f = try ComicFixture("chapter-1", 5)
    defer { f.clean() }
    try await checkFallback(f)
  }

  private func checkImage(_ id: String, _ format: FormatType, rar: Bool = false) async throws {
    let f = try ComicFixture(id, 1, format, ext: "cbr")
    defer { f.clean() }
    let png = try comicTestPNG()
    if rar {
      try storedComicRar("001.png", png).write(to: f.file)
    } else {
      try await f.zip([("001.png", png)])
    }
    let pages = try #require(await f.pages().last)
    #expect(pages.map(\.id) == ["001.png"])
    let page = try persistenceSingle(pages)
    let result = try await f.source.loadPageImage(item: f.item, page: page, priority: .Visible)
    #expect(result.image != nil)
  }

  @Test("downloaded archive reading tolerates cbr catalog metadata for zip bytes")
  func wrongFormat() async throws { try await checkImage("chapter-wrong-format", .CBR) }

  @Test("downloaded archive reading tolerates cbz catalog metadata for cbr extension")
  func wrongExtension() async throws { try await checkImage("chapter-wrong-extension", .CBZ) }

  @Test("downloaded archive reading loads real cbr archive pages")
  func realCBR() async throws { try await checkImage("chapter-real-cbr", .CBR, rar: true) }

  @Test("observe pages recovers stale empty downloaded archive entry cache")
  func staleEmptyCache() async throws {
    let f = try ComicFixture("chapter-cached-empty", 5)
    defer { f.clean() }
    f.cache.put(itemId: f.item.id, entryNames: [])
    try await checkFallback(f)
    #expect(f.cache.get(itemId: f.item.id) == ["001.jpg", "003.jpg"])
  }

  @Test("diagnostic reports missing downloaded archive details")
  func missing() throws {
    let f = try ComicFixture("chapter-1", nil)
    defer { f.clean() }
    let diagnostic = f.source.pagesUnavailableDiagnostic(item: f.item)
    #expect(diagnostic.title == "Downloaded comic file was not found")
    #expect(diagnostic.detail.contains("itemId=\(f.item.id)"))
    #expect(diagnostic.detail.contains("pageCount=unknown"))
    #expect(diagnostic.detail.contains("cachedEntries=not loaded"))
  }

  @Test("diagnostic updates after inspecting empty downloaded archive")
  func empty() async throws {
    let f = try ComicFixture("chapter-empty", nil)
    defer { f.clean() }
    try await f.zip([])
    var diagnostics: [ComicPagesUnavailableDiagnostic] = []
    for try await value in f.source.observePagesUnavailableDiagnostic(item: f.item) {
      diagnostics.append(value)
    }
    #expect(diagnostics.first?.title == "Downloaded comic pages are still being inspected")
    let last = try #require(diagnostics.last)
    #expect(last.title == "Downloaded comic archive has no entries")
    #expect(last.detail.contains("fileBytes="))
    #expect(last.detail.contains("firstBytes=50 4b"))
    #expect(last.detail.contains("archiveEntries=0"))
    #expect(last.detail.contains("imageEntries=0"))
    #expect(last.detail.contains("cachedEntries=0"))
  }

  @Test("page preview is stored in persistent preview cache")
  func preview() async throws {
    let f = try ComicFixture("chapter-preview-cache", 1, persist: true)
    defer { f.clean() }
    try await f.zip([("001.png", try comicTestPNG())])
    let page = ComicPageSpec(id: "0", pageIndex: 0, contentDescription: "Downloaded Comic page 1")
    let preview = try await f.source.loadPagePreview(item: f.item, page: page)
    #expect(preview.image != nil)
    let files = try FileManager.default.contentsOfDirectory(at: f.previews, includingPropertiesForKeys: nil)
    #expect(
      try files.contains {
        let attrs = try $0.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        return attrs.isRegularFile == true && (attrs.fileSize ?? 0) > 0
      })
  }

  @Test(
    "downloaded comic invalidation clears copied rar archive cache",
    .disabled("Android content URI copy cache has no iOS counterpart"))
  func copiedRar() throws {
    let f = try ComicFixture("chapter-rar-cache", 1, .CBR, ext: "cbr")
    defer { f.clean() }
    try Data([1]).write(to: f.file)
    let copy = try f.cacheFile("comic-archives/copied.cbr")
    f.dispatcher.invalidate(itemId: f.item.id)
    #expect(!FileManager.default.fileExists(atPath: copy.path))
  }

  @Test(
    "clear all trim clears copied zip archive cache",
    .disabled("Android content URI copy cache has no iOS counterpart"))
  func copiedZipClear() async throws {
    let f = try ComicFixture("unused", nil, includeSource: false)
    defer { f.clean() }
    let copy = try f.cacheFile("comic-zip-archives/downloaded-clear-all.cbz")
    try await f.source.trimMemoryCaches(request: .ClearAll)
    #expect(!FileManager.default.fileExists(atPath: copy.path))
  }

  @Test(
    "non clear trim keeps copied zip archive cache",
    .disabled("Android content URI copy cache has no iOS counterpart"))
  func copiedZipKeep() async throws {
    let f = try ComicFixture("unused", nil, includeSource: false)
    defer { f.clean() }
    let copy = try f.cacheFile("comic-zip-archives/downloaded-drop-previews.cbz")
    try await f.source.trimMemoryCaches(request: .dropPreviewsAndDistantPages(nil))
    #expect(FileManager.default.fileExists(atPath: copy.path))
  }

  @Test func endScopeAndReopenNeverReusesTaggedSolidEntry() async throws {
    let f = try ComicFixture("solid", 1, .CBR, ext: "cbr")
    defer { f.clean() }
    let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent("FeatureReaderComicsTests/Fixtures/rar4-solid.rar")
    try FileManager.default.copyItem(at: fixture, to: f.file)
    let codec = RarComicArchiveCodec(cacheDirectory: f.root)
    let name = try #require(await codec.listEntries(archiveURL: f.file).last)
    let original = try #require(await codec.readEntryBytes(archiveURL: f.file, entryName: name))
    let directory = try #require(codec.solidExtractionDirectory(f.file))
    let tag = Data("old extraction".utf8)
    try tag.write(to: directory.appendingPathComponent(name.sha256Hex()))
    #expect(try await codec.readEntryBytes(archiveURL: f.file, entryName: name) == tag)

    f.dispatcher.invalidate(itemId: f.item.id)
    f.scope.cancel()
    try await drainReaderScope(f.scope)
    let fresh = RarComicArchiveCodec(cacheDirectory: f.root)
    #expect(try await fresh.readEntryBytes(archiveURL: f.file, entryName: name) == original)
  }

  @Test @MainActor func addedInvalidationClearsEntriesAndSolidExtractionButPreservesDownload() async throws {
    let f = try ComicFixture("chapter-rar-cache", 1, .CBR, ext: "cbr")
    defer { f.clean() }
    try storedComicRar("001.png", comicTestPNG()).write(to: f.file)
    let codec = RarComicArchiveCodec(cacheDirectory: f.root)
    let old = try #require(codec.solidExtractionDirectory(f.file))
    let extracted = try f.cacheFile("comic-archives-solid/\(old.lastPathComponent)/001.png")
    _ = try await f.pages()
    #expect(f.cache.get(itemId: f.item.id) == ["001.png"])
    f.dispatcher.invalidate(itemId: f.item.id)
    #expect(f.cache.get(itemId: f.item.id) == nil)
    let current = try #require(codec.solidExtractionDirectory(f.file))
    #expect(current != old)
    #expect(!FileManager.default.fileExists(atPath: current.appendingPathComponent("001.png").path))
    try await drainReaderScope(f.scope)
    #expect(!FileManager.default.fileExists(atPath: extracted.path))
    #expect(FileManager.default.fileExists(atPath: f.file.path))
  }
}
