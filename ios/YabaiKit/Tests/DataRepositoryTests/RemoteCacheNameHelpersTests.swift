import CoreModel
import CryptoKit
import DataRepository
import Foundation
import Testing

struct RemoteCacheNameHelpersTests {
  @Test func safeFileSegmentReplacesEachScalar() {
    #expect("aZ09._- /:📖é".toSafeFileSegment() == "aZ09._-_____" )
  }
  @Test(arguments: ["", "abc", "https://example.com/cover", "日本語"])
  func sha256PrefixMatchesSpec(input: String) {
    let expected = SHA256.hash(data: Data(input.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    #expect(input.toStableCacheHashSegment() == expected)
    #expect(input.toStableCacheHashSegment().count == 16)
    #expect("".toStableCacheHashSegment() == "e3b0c44298fc1c14")
    #expect("abc".toStableCacheHashSegment() == "ba7816bf8f01cfea")
  }
  @Test func coverIdentityFiltersOnlyApiKeyPreservingQueryOrderAndCase() {
    let item = artifactItem()
    let cases: [(String, String)] = [
      ("https://Example.com:443/a%20b?x=1&APIKEY=secret&y=2#frag", "https://Example.com:443/a%20b?x=1&y=2#frag"),
      ("https://example.com/a?apiKey=secret", "https://example.com/a"),
      ("https://example.com/a?APIKEY", "https://example.com/a"),
      ("https://example.com/a?apikey=x&apiKey=y", "https://example.com/a"),
      ("https://example.com/a?notapikey=x&apiKeyExtra=y", "https://example.com/a?notapikey=x&apiKeyExtra=y"),
      ("https://example.com/a%2Fb?x=one%26apiKey=hidden", "https://example.com/a/b?x=one"),
      ("https://example.com/a?%61piKey=x&y=a%20b", "https://example.com/a?y=a%20b"),
      ("https://example.com/a?", "https://example.com/a"),
      ("https://example.com/a?x=1&&apiKey=x&", "https://example.com/a?x=1&&"),
      ("https://example.com/bad path?apiKey=x", "https://example.com/bad path?apiKey=x"),
      ("https://example.com/%zz", "https://example.com/%zz"),
      ("relative/a?apiKey=x&v=1", "relative/a?v=1"),
    ]
    for (input, identity) in cases {
      let hash = SHA256.hash(data: Data(identity.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
      #expect(item.coverIdentityFileSegment(coverUrl: input) == "cover-" + hash, "input: \(input)")
    }
    #expect(item.coverIdentityFileSegment(coverUrl: nil) == nil)
    #expect(item.coverIdentityFileSegment(coverUrl: " \t") == nil)
    let covered = item.copy { $0.coverUrl = "https://example.com/a" }
    #expect(covered.coverIdentityFileSegment() == covered.coverIdentityFileSegment(coverUrl: covered.coverUrl))
  }
  @Test func alternateNamesPreserveOrderDedupeAndExcludeBaseAndWrongSource() {
    let item = artifactItem(.GRIMMORY).copy { $0.coverUrl = "https://primary.example.com/api/v1/media/book/1/thumbnail?apiKey=x" }
    let session = AccessSession(baseUrl: "https://primary.example.com", backupBaseUrl: "https://backup.example.com", activeBaseUrl: "https://active.example.com")
    let name: (ReadableItem, String, String?) -> String = { _, ext, url in (url ?? "nil") + "." + ext }
    #expect(item.alternateAddressCoverCacheFileNames(extension: "jpg", session: session, cacheFileName: name) == [
      "https://active.example.com/api/v1/media/book/1/thumbnail?apiKey=x.jpg", "https://backup.example.com/api/v1/media/book/1/thumbnail?apiKey=x.jpg"])
    #expect(item.alternateAddressCoverCacheFileNames(extension: "jpg", session: session, cacheFileName: { _, _, _ in "same" }).isEmpty)
    #expect(item.alternateAddressCoverCacheFileNames(extension: "jpg", session: session, cacheFileName: { _, _, url in
      url?.contains("primary") == true ? "base" : "alternate"
    }) == ["alternate"])
    #expect(item.alternateAddressCoverCacheFileNames(extension: "jpg", session: nil, cacheFileName: name).isEmpty)
    #expect(item.alternateAddressCoverCacheFileNames(extension: "jpg", session: session.copy { $0.sourceType = .KAVITA }, cacheFileName: name).isEmpty)
    #expect(item.copy { $0.coverUrl = " " }.alternateAddressCoverCacheFileNames(extension: "jpg", session: session, cacheFileName: name).isEmpty)
    #expect(item.copy { $0.coverUrl = "https://cdn.example.com/cover" }.alternateAddressCoverCacheFileNames(extension: "jpg", session: session, cacheFileName: name).isEmpty)
  }
}
