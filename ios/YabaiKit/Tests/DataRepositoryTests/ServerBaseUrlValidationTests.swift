import DataRepository
import Testing

struct ServerBaseUrlValidationTests {
  @Test(arguments: ["", " \t\n", "/", "////", "example.com", "ftp://example.com", "http://", "https:///path",
                    "https://bad host", "https://bad_host", "https://example.com/%zz", "https://example.com/a b"])
  func invalidUrlsUseSchemeMessage(value: String) {
    #expect(validateServerBaseUrl(baseUrl: value) == .invalid(message: SERVER_URL_SCHEME_MESSAGE))
    #expect(normalizeServerBaseUrl(baseUrl: value) == nil)
    #expect(SERVER_URL_SCHEME_MESSAGE == "Enter a server URL that starts with http:// or https://.")
  }
  @Test func validUrlsPreserveCasePortsPathsQueriesAndFragments() {
    for (input, normalized, cleartext) in [
      (" HTTPS://Example.COM:443/base/// ", "HTTPS://Example.COM:443/base", false),
      ("http://localhost:8080/", "http://localhost:8080", true),
      ("HTTP://127.0.0.1", "HTTP://127.0.0.1", true),
      ("https://example.com/a%20b?q=x%20y#frag", "https://example.com/a%20b?q=x%20y#frag", false),
      ("https://[::1]:8080/", "https://[::1]:8080", false),
    ] {
      #expect(validateServerBaseUrl(baseUrl: input) == .valid(normalizedBaseUrl: normalized, cleartextWarningMessage: cleartext ? HTTP_WARNING_MESSAGE : nil))
      #expect(normalizeServerBaseUrl(baseUrl: input) == normalized)
    }
    #expect(HTTP_WARNING_MESSAGE == "HTTP is not encrypted. Use HTTPS when possible.")
  }
}
