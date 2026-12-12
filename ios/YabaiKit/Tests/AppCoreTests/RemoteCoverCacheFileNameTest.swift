import CoreModel
import DataRepository
import Foundation
import Testing

struct RemoteCoverCacheFileNameTest {
  private func item(_ url: String?) -> ReadableItem {
    ReadableItem(id: "kavita:item:1", sourceType: .KAVITA, libraryId: "kavita:library:1", remoteId: "1",
      title: "Kavita Item", format: .CBZ, coverUrl: url)
  }

  @Test func remoteCoverCacheFileNameChangesWhenCoverIdentityChanges() {
    let a = item(chapterURL + "1&apiKey=token-1"), b = item(chapterURL + "2&apiKey=token-1")
    #expect(a.remoteCacheFileName(extension: "cover") != b.remoteCacheFileName(extension: "cover"))
  }

  @Test func remoteCoverCacheFileNameIgnoresApiKeyChanges() {
    let a = item(chapterURL + "1&apiKey=token-1"), b = item(chapterURL + "1&apiKey=token-2")
    #expect(a.remoteCacheFileName(extension: "cover") == b.remoteCacheFileName(extension: "cover"))
  }

  @Test func remoteCoverCacheFileNameStoresHashedCoverIdentity() {
    let name = item(chapterURL + "1&apiKey=secret-token").remoteCacheFileName(extension: "cover")
    #expect(name.range(of: "-cover-", options: .literal) != nil)
    #expect(name.range(of: "secret-token", options: .literal) == nil)
    #expect(name.range(of: "chapter-cover", options: .literal) == nil)
  }

  @Test func legacyFallbackNamesAreOnlyUsedWhenCoverIdentityIsAbsent() {
    let a = item(chapterURL + "1&apiKey=token-1"), b = item(nil)
    #expect(a.remoteLegacyCacheFileNames(extension: "cover").isEmpty)
    #expect(a.remoteLegacyCacheFileNames(extension: "cover").isEmpty)
    // The server helper forwards with fileKey = remoteFileId.
    #expect(a.remoteLegacyCacheFileNames(extension: "cover", fileKey: a.remoteFileId).isEmpty)
    #expect(b.remoteLegacyCacheFileNames(extension: "cover") == ["kavita_item_1.cover"])
    #expect(b.remoteLegacyCacheFileNames(extension: "cover") == ["kavita_item_1.cover"])
    #expect(b.remoteLegacyCacheFileNames(extension: "cover", fileKey: b.remoteFileId) == ["kavita_item_1.cover"])
  }
}
