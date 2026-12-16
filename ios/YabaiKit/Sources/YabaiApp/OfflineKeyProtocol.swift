#if DEBUG && targetEnvironment(simulator)
import Foundation

/// Only installed in a disposable UI test process. Reject every request locally.
final class OfflineKeyProtocol: URLProtocol {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    guard let url = request.url, url.path == "/v2/usage",
      let response = HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil)
    else {
      client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
      return
    }
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data("{}".utf8))
    client?.urlProtocolDidFinishLoading(self)
  }

  /// Announce the isolated session to the runner before it submits the synthetic input.
  static func announceReady() {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
      CFNotificationName("com.example.unifiedreader.offlineKeyReady" as CFString), nil, nil, true)
  }
}
#endif
