import CoreModel
import DataRepository
import Foundation

struct AccessSession: AccessTokenStoredSession, AddressedSession, Hashable, ModelCopying {
  var sourceType: SourceType = .GRIMMORY
  var displayName = "Server"
  var baseUrl = "https://example.com"
  var backupBaseUrl: String?
  var activeBaseUrl: String?
  var username = "reader"
  var accessToken = "stale-access-token"
  var refreshToken: String? = "refresh-token"
  func withActiveBaseUrl(_ activeBaseUrl: String) -> Self { copy { $0.activeBaseUrl = activeBaseUrl } }
}
final class AccessStore: SourceSessionStore {
  let sessionFlow: CurrentValueFlow<AccessSession?>
  let saves = Recorder<[AccessSession]>([])
  var failure: (any Error)? { error.value }
  let error = Recorder<(any Error)?>(nil)
  init(_ session: AccessSession? = AccessSession()) { sessionFlow = CurrentValueFlow(session) }
  func save(session: AccessSession) async throws {
    if let failure { throw failure }
    saves.update { $0.append(session) }; sessionFlow.set(session)
  }
  func clear() async throws {
    if let failure { throw failure }
    sessionFlow.set(nil)
  }
}
struct Unauthorized: Error, Equatable {}
final class MemorySecureStorage: SessionSecureStorage {
  struct State: Sendable {
    var values: [String: Data] = [:]
    var failRead = false
    var failWrite = false
    var failDelete = false
    var writeOnMainThread: Bool?
    var deleteOnMainThread: Bool?
  }
  let state = Recorder(State())
  func read(account: String) throws -> Data? {
    try state.update {
      if $0.failRead { throw TestError("read failed") }
      return $0.values[account]
    }
  }
  func write(account: String, data: Data) throws {
    try state.update {
      $0.writeOnMainThread = Thread.isMainThread
      if $0.failWrite { throw TestError("write failed") }
      $0.values[account] = data
    }
  }
  func delete(account: String) throws {
    try state.update {
      $0.deleteOnMainThread = Thread.isMainThread
      if $0.failDelete { throw TestError("delete failed") }
      $0.values[account] = nil
    }
  }
}
actor AccessGate {
  private var opened = false
  private var continuations: [CheckedContinuation<Void, Never>] = []
  func wait() async {
    if opened { return }
    await withCheckedContinuation { continuations.append($0) }
  }
  func open() {
    opened = true
    for continuation in continuations { continuation.resume() }
    continuations.removeAll()
  }
}
func credentialStore(_ storage: any SessionSecureStorage, account: String = "test") -> KeychainCredentialStore<AccessSession> {
  KeychainCredentialStore(storage: storage, account: account, sourceName: "Test", sessionFrom: { fields, decrypt in
    AccessSession(displayName: fields.displayName, baseUrl: fields.baseUrl,
                  backupBaseUrl: fields.backupBaseUrl, activeBaseUrl: fields.activeBaseUrl,
                  username: fields.username, accessToken: fields.accessToken, refreshToken: fields.refreshToken)
  })
}
