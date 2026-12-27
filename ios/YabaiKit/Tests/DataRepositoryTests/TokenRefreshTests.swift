import DataRepository
import Foundation
import Testing

struct TokenRefreshTests {
  private func renewal(_ calls: Recorder<[String]>) -> TokenRenewal<AccessSession> {
    TokenRenewal(isUnauthorized: { $0 is Unauthorized }, refreshSession: { token in
      calls.update { $0.append(token) }
      return AccessSession(accessToken: "new", refreshToken: "next")
    }, tokensOf: { ($0.accessToken, $0.refreshToken) })
  }
  @Test func successfulRequestReturnsOriginalTokens() async throws {
    let calls = Recorder<[String]>([])
    let result = try await renewal(calls).run(accessToken: "old", refreshToken: "refresh") { $0 }
    #expect(result.value == "old" && result.accessToken == "old" && result.refreshToken == "refresh")
    #expect(result.refreshedSession == nil && calls.value.isEmpty)
  }
  @Test func unauthorizedRenewsThenRetriesOnce() async throws {
    let calls = Recorder<[String]>([])
    let attempts = Recorder<[String]>([])
    let result = try await renewal(calls).run(accessToken: "old", refreshToken: "refresh") { token in
      attempts.update { $0.append(token) }
      if token == "old" { throw Unauthorized() }; return "ok"
    }
    #expect(result.value == "ok" && result.accessToken == "new" && result.refreshToken == "next")
    #expect(result.refreshedSession?.accessToken == "new")
    #expect(attempts.value == ["old", "new"] && calls.value == ["refresh"])
    await #expect(throws: Unauthorized.self) {
      try await renewal(calls).run(accessToken: "old", refreshToken: "refresh") { _ -> String in throw Unauthorized() }
    }
    #expect(calls.value.count == 2)
  }
  @Test(arguments: [nil, "", " \t\n"] as [String?])
  func missingRefreshRethrows(refresh: String?) async {
    let calls = Recorder<[String]>([])
    await #expect(throws: Unauthorized.self) {
      try await renewal(calls).run(accessToken: "old", refreshToken: refresh) { _ -> String in throw Unauthorized() }
    }
    #expect(calls.value.isEmpty)
  }
  @Test func non401AndCancellationAreRethrown() async {
    let calls = Recorder<[String]>([])
    await #expect(throws: TestError("not401")) {
      try await renewal(calls).run(accessToken: "old", refreshToken: "refresh") { _ -> String in throw TestError("not401") }
    }
    let cancel = TokenRenewal<AccessSession>(isUnauthorized: { _ in true }, refreshSession: { _ in
      calls.update { $0.append("bad") }; return AccessSession()
    }, tokensOf: { ($0.accessToken, $0.refreshToken) })
    await #expect(throws: CancellationError.self) {
      try await cancel.run(accessToken: "old", refreshToken: "refresh") { _ -> String in throw CancellationError() }
    }
    #expect(calls.value.isEmpty)
  }
  @Test func refreshingTokensCarriesLatestSessionAcrossRequests() async throws {
    let calls = Recorder<[String]>([])
    let tokens = RefreshingTokens(accessToken: "old", refreshToken: "refresh", renewal: renewal(calls))
    #expect(tokens.result(value: 0).refreshedSession == nil)
    #expect(try await tokens.run { token in
      if token == "old" { throw Unauthorized() }; return 1
    } == 1)
    #expect(try await tokens.run { $0 } == "new")
    let result = tokens.result(value: "done")
    #expect(result.value == "done" && result.accessToken == "new" && result.refreshToken == "next")
    #expect(result.refreshedSession?.accessToken == "new" && calls.value == ["refresh"])
    await #expect(throws: TestError.self) { try await tokens.run { _ -> Int in throw TestError("failed") } }
    #expect(tokens.result(value: "done") == result)
  }
  @Test func refreshFailureRethrownAndNilNextTokenRetained() async throws {
    let failing = TokenRenewal<AccessSession>(isUnauthorized: { _ in true }, refreshSession: { _ in throw TestError("renewal") },
                                             tokensOf: { ($0.accessToken, $0.refreshToken) })
    await #expect(throws: TestError("renewal")) {
      try await failing.run(accessToken: "old", refreshToken: "r") { _ -> Int in throw Unauthorized() }
    }
    let renewal = TokenRenewal<AccessSession>(isUnauthorized: { $0 is Unauthorized },
      refreshSession: { _ in AccessSession(accessToken: "new", refreshToken: nil) }, tokensOf: { ($0.accessToken, $0.refreshToken) })
    let result = try await renewal.run(accessToken: "old", refreshToken: "r") {
      if $0 == "old" { throw Unauthorized() }; return $0
    }
    #expect(result.refreshToken == nil)
  }
}

extension TokenRefreshTests {
  @Test func retryFailureKeepsRotatedPair() async throws {
    let tokens = RefreshingTokens(accessToken: "old", refreshToken: "r", renewal: renewal(Recorder([])))
    await #expect(throws: CancellationError.self) {
      try await tokens.run { token in
        if token == "old" { throw Unauthorized() }
        throw CancellationError()
      }
    }
    #expect(try await tokens.run { $0 } == "new")
    #expect(tokens.result(value: ()).refreshToken == "next")
  }
}
