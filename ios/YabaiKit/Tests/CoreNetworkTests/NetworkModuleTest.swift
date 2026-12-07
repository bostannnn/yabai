import Foundation
import Testing
import CoreNetwork

struct NetworkModuleTest {
  @Test func defaultConfiguration() {
    let client = buildHttpClient()
    defer { client.invalidateAndCancel() }
    let config = client.configuration
    #expect(config.timeoutIntervalForRequest == 5)
    #expect(config.timeoutIntervalForResource == URLSessionConfiguration.default.timeoutIntervalForResource)
    #expect(config.httpCookieStorage == nil)
    #expect(!config.httpShouldSetCookies)
    #expect(config.urlCache == nil)
    #expect(config.requestCachePolicy == .reloadIgnoringLocalCacheData)
    #expect(config.httpAdditionalHeaders?["Accept"] as? String == "application/json")
  }

  @Test(arguments: [(Int64(8_000), Int64(15_000)), (15_000, 30_000), (2_000, 1_234)])
  func longerAndFractionalSocketTimeouts(timeouts: (Int64, Int64)) {
    let client = buildHttpClient(connectTimeoutMillis: timeouts.0, socketTimeoutMillis: timeouts.1)
    defer { client.invalidateAndCancel() }
    #expect(client.configuration.timeoutIntervalForRequest == Double(timeouts.1) / 1_000)
    #expect(client.configuration.timeoutIntervalForResource == URLSessionConfiguration.default.timeoutIntervalForResource)
  }

  @Test func connectTimeoutDoesNotMasqueradeAsRequestTimeout() {
    let client = buildHttpClient(connectTimeoutMillis: 1)
    defer { client.invalidateAndCancel() }
    #expect(client.configuration.timeoutIntervalForRequest == 5)
    #expect(client.configuration.timeoutIntervalForResource == URLSessionConfiguration.default.timeoutIntervalForResource)
  }
}
