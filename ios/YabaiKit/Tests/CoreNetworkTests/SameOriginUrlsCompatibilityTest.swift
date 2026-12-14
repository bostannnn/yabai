import Testing
import CoreNetwork

/// Additional realistic parsing/resolution boundaries checked against java.net.URI on JDK 21.
/// The supplied Kotlin oracle remains untouched.
struct SameOriginUrlsCompatibilityTest {
  @Test(arguments: [
    ("/bad%", nil), ("/bad%2G", nil), ("/raw[bracket]", nil),
    ("/ok?q=[x]", "https://books.example/ok?q=[x]"),
    ("/raw\\slash", nil), ("/raw\tspace", nil), ("/double#fragment#bad", nil),
    ("//books.example:2147483648/a", nil), ("//books.example:65536/a", nil),
    ("//books.example:/a", "https://books.example/a"),
    ("//books.example./a", nil), ("//books_example/a", nil),
    ("//books.example@evil.example/a", nil),
    ("//evil.example@books.example/a", "https://evil.example@books.example/a"),
    ("api//pages/../cover", "https://books.example/kavita/api/cover"),
    ("../../cover", "https://books.example/../cover"),
    ("./", "https://books.example/kavita/"), ("../", "https://books.example/"),
    ("api/..", "https://books.example/kavita/"),
    ("api/.", "https://books.example/kavita/api/"),
    ("./api/../", "https://books.example/kavita/"),
    ("/%2e%2e/cover", "https://books.example/%2e%2e/cover"),
    ("///cover", "https://books.example/cover"), ("//", nil), ("https:cover", nil),
    ("https://books.example/api/../cover", "https://books.example/api/../cover"),
  ] as [(String, String?)])
  func additionalJavaCases(testCase: (String, String?)) {
    #expect(resolveSameOriginUrl(testCase.0, baseUrl: "https://books.example/kavita") == testCase.1)
  }

  @Test(arguments: [
    ("", "https://books.example/"),
    ("?page=2", "https://books.example/?page=2"),
    ("#preview", "https://books.example/kavita?token=abc/#preview"),
    ("cover", "https://books.example/cover"),
  ])
  func rawBaseQueryIsNotTreatedAsADirectory(testCase: (String, String)) {
    #expect(resolveSameOriginUrl(testCase.0, baseUrl: "https://books.example/kavita?token=abc") == testCase.1)
  }

  @Test func parsedSpellingVersusResolvedAuthority() {
    #expect(resolveSameOriginUrl("https://books.example:000443/a", baseUrl: "https://books.example")
      == "https://books.example:000443/a")
    #expect(resolveSameOriginUrl("a", baseUrl: "https://books.example:000443")
      == "https://books.example:443/a")
    #expect(resolveSameOriginUrl("https://books.example:/a", baseUrl: "https://books.example")
      == "https://books.example:/a")
    #expect(resolveSameOriginUrl("a", baseUrl: "https://books.example:") == "https://books.example/a")
  }

  @Test(arguments: ["", "books.example", "https://exa mple", "https://books_example",
    "https://[broken]", "https://books.example:2147483648", "mailto:a@books.example"])
  func invalidBasesCannotAuthorizeCredentials(base: String) {
    #expect(resolveSameOriginUrl("https://books.example/cover", baseUrl: base) == nil)
  }
}
