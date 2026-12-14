import CoreModel
import DataRepository
import Testing

struct RemoteCacheNamesTest {
  @Test("Swift default-argument overloads preserve omitted versus explicit nil cache keys")
  func defaultArguments() {
    let item = ReadableItem(
      id: "book:1", sourceType: .GRIMMORY, libraryId: "lib", remoteFileType: "file/2",
      title: "Book", format: .EPUB, coverUrl: "https://example.test/cover?apiKey=secret")
    let identity = item.coverIdentityFileSegment() ?? ""
    #expect(item.remoteCacheFileName(extension: "jpg") == "book_1-file_2-\(identity).jpg")
    #expect(item.remoteCacheFileName(extension: "jpg", coverUrl: nil) == "book_1-file_2.jpg")
    #expect(item.remoteCacheFileName(extension: "jpg", fileKey: nil) == "book_1-\(identity).jpg")
    #expect(item.remoteCacheFileName(extension: "jpg", coverUrl: nil, fileKey: nil) == "book_1.jpg")
    #expect(item.remoteLegacyCacheFileNames(extension: "jpg").isEmpty)
    var noCover = item
    noCover.coverUrl = nil
    #expect(noCover.remoteLegacyCacheFileNames(extension: "jpg") == ["book_1-file_2.jpg"])
    #expect(noCover.remoteLegacyCacheFileNames(extension: "jpg", fileKey: nil) == ["book_1.jpg"])
  }
}
