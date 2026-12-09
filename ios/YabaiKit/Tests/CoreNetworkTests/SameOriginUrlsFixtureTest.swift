import Foundation
import Testing
import CoreNetwork

private struct URLFixtureDocument: Decodable {
  let functions: [String: [URLFixtureCase]]
}

private struct URLFixtureCase: Decodable {
  struct Input: Decodable {
    let url: String
    let baseUrl: String
  }
  let name: String
  let input: Input
  let output: String?
}

struct SameOriginUrlsFixtureTest {
  @Test func kotlinOracle() throws {
    let url = try #require(Bundle.module.url(
      forResource: "same-origin-urls", withExtension: "json", subdirectory: "Fixtures"
    ), "Missing same-origin-urls.json")
    let document = try JSONDecoder().decode(URLFixtureDocument.self, from: Data(contentsOf: url))
    let cases = try #require(document.functions["resolveSameOriginUrl"], "Missing resolveSameOriginUrl function key")
    try #require(!cases.isEmpty, "Empty resolveSameOriginUrl function key")
    for testCase in cases {
      let actual = resolveSameOriginUrl(testCase.input.url, baseUrl: testCase.input.baseUrl)
      // Compare exact code units, including spelling and Unicode representation.
      #expect(actual.map { Array($0.utf16) } == testCase.output.map { Array($0.utf16) },
        "\(testCase.name): url=\(String(reflecting: testCase.input.url)), baseUrl=\(String(reflecting: testCase.input.baseUrl)); expected=\(String(reflecting: testCase.output)), actual=\(String(reflecting: actual))")
    }
    print("CoreNetwork Kotlin URL oracle: \(cases.count) cases checked")
  }
}
