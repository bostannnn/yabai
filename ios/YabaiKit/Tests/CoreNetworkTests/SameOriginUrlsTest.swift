import Testing
import CoreNetwork

struct SameOriginUrlsTest {
  private let base = "http://192.168.50.60:5000"

  @Test func resolvesARelativePathAgainstTheServer() {
    #expect(resolveSameOriginUrl("/api/image/1", baseUrl: base) == "http://192.168.50.60:5000/api/image/1")
    #expect(resolveSameOriginUrl("api/image/1", baseUrl: "\(base)/") == "http://192.168.50.60:5000/api/image/1")
  }

  @Test func keepsAnAbsoluteUrlOnTheSameServer() {
    #expect(resolveSameOriginUrl("http://192.168.50.60:5000/cover.jpg", baseUrl: base) == "http://192.168.50.60:5000/cover.jpg")
    #expect(resolveSameOriginUrl("HTTP://192.168.50.60:5000/cover.jpg", baseUrl: base) == "HTTP://192.168.50.60:5000/cover.jpg")
  }

  @Test func treatsTheDefaultPortAsWrittenOut() {
    #expect(resolveSameOriginUrl("https://books.example:443/c.jpg", baseUrl: "https://books.example") == "https://books.example:443/c.jpg")
  }

  @Test func refusesAnotherServer() {
    #expect(resolveSameOriginUrl("http://evil.example/cover.jpg", baseUrl: base) == nil)
    #expect(resolveSameOriginUrl("http://192.168.50.60:6060/cover.jpg", baseUrl: base) == nil)
    #expect(resolveSameOriginUrl("https://192.168.50.60:5000/cover.jpg", baseUrl: base) == nil)
    #expect(resolveSameOriginUrl("//evil.example/cover.jpg", baseUrl: base) == nil)
  }

  @Test func refusesSomethingThatIsNotAUrl() {
    #expect(resolveSameOriginUrl("http://exa mple/", baseUrl: base) == nil)
  }
}
