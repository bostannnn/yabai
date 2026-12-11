import CoreModel
import DataRepository
import Testing

struct SourceSessionContractsTests {
  @Test func candidatesKeepOrderAndLiteralDeduplication() {
    var session = AccessSession(baseUrl: "primary", backupBaseUrl: "backup", activeBaseUrl: "active")
    #expect(session.configuredBaseUrlCandidates() == ["primary", "backup"])
    #expect(session.baseUrlCandidates() == ["active", "primary", "backup"])
    session.activeBaseUrl = "backup"
    #expect(session.baseUrlCandidates() == ["backup", "primary"])
    session.backupBaseUrl = "primary"
    #expect(session.configuredBaseUrlCandidates() == ["primary"])
    session.activeBaseUrl = " \t"
    session.backupBaseUrl = " "
    #expect(session.baseUrlCandidates() == ["primary"])
    session.baseUrl = ""
    #expect(session.baseUrlCandidates() == [""])
    session.baseUrl = "https://example.com/é"
    session.backupBaseUrl = "https://example.com/e\u{301}"
    #expect(session.configuredBaseUrlCandidates().count == 2)
  }
  @Test func serverIdentityUsesExactUsernameAndConfiguredAddressIntersection() {
    let session = AccessSession(baseUrl: "primary", backupBaseUrl: "backup", activeBaseUrl: "active")
    #expect(session.matchesServerIdentity(baseUrl: "primary", backupBaseUrl: nil, username: "reader"))
    #expect(session.matchesServerIdentity(baseUrl: "different", backupBaseUrl: "backup", username: "reader"))
    #expect(session.matchesServerIdentity(baseUrl: "backup", backupBaseUrl: "primary", username: "reader"))
    #expect(!session.matchesServerIdentity(baseUrl: "active", backupBaseUrl: nil, username: "reader"))
    #expect(!session.matchesServerIdentity(baseUrl: "PRIMARY", backupBaseUrl: " ", username: "reader"))
    #expect(!session.matchesServerIdentity(baseUrl: "primary", backupBaseUrl: nil, username: "Reader"))
  }
  @Test func activeSessionAndForSourceFilterWithoutReordering() {
    let store = AccessStore()
    let grimmory = artifactItem(.GRIMMORY), kavita = artifactItem(.KAVITA)
    #expect(store.activeSessionFor(item: grimmory) == AccessSession())
    #expect(store.activeSessionFor(item: kavita) == nil)
    store.sessionFlow.set(nil)
    #expect(store.activeSessionFor(item: grimmory) == nil)
    let next = grimmory.copy { $0.id = "another" }
    #expect([grimmory, kavita, next].forSource(.GRIMMORY) == [grimmory, next])
    #expect([grimmory, kavita].forSource(.LOCAL).isEmpty)
  }
}

extension SourceSessionContractsTests {
  @Test func portedValuesUseLiteralStringEqualityAndHashing() {
    let one = StoredSessionFields(displayName: "é", baseUrl: "base", backupBaseUrl: nil, activeBaseUrl: nil,
                                  username: "reader", accessToken: "token", refreshToken: nil)
    let two = StoredSessionFields(displayName: "e\u{301}", baseUrl: "base", backupBaseUrl: nil, activeBaseUrl: nil,
                                  username: "reader", accessToken: "token", refreshToken: nil)
    #expect(Set([one, two]).count == 2)
    #expect(Set([RemoteServerAddressResult(value: 1, activeBaseUrl: "é"),
                 RemoteServerAddressResult(value: 1, activeBaseUrl: "e\u{301}")]).count == 2)
    let a = TokenRefreshResult<Int, Int>(value: 1, accessToken: "é", refreshToken: nil, refreshedSession: nil)
    let b = TokenRefreshResult<Int, Int>(value: 1, accessToken: "e\u{301}", refreshToken: nil, refreshedSession: nil)
    #expect(Set([a, b]).count == 2)
    #expect(Set([ServerBaseUrlValidation.valid(normalizedBaseUrl: "é", cleartextWarningMessage: nil),
                 ServerBaseUrlValidation.valid(normalizedBaseUrl: "e\u{301}", cleartextWarningMessage: nil)]).count == 2)
  }
}
