import CoreModel
import Foundation
import Security
import Synchronization
import os

public protocol SessionSecureStorage: Sendable {
  func read(account: String) throws -> Data?
  func write(account: String, data: Data) throws
  func delete(account: String) throws
}

public struct KeychainSessionSecureStorage: SessionSecureStorage {
  public let service: String
  public init(service: String) { self.service = service }
  private func query(_ account: String) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword,
     kSecAttrService as String: service, kSecAttrAccount as String: account]
  }
  public func read(account: String) throws -> Data? {
    var query = query(account)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess else { throw KeychainStorageError(status: status) }
    guard let data = result as? Data else { throw KeychainStorageError(status: errSecDecode) }
    return data
  }
  public func write(account: String, data: Data) throws {
    let attributes: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    var status = SecItemUpdate(query(account) as CFDictionary, attributes as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(query(account).merging(attributes) { _, value in value } as CFDictionary, nil)
      // A second writer may have created the item between update and add.
      if status == errSecDuplicateItem {
        status = SecItemUpdate(query(account) as CFDictionary, attributes as CFDictionary)
      }
    }
    guard status == errSecSuccess else { throw KeychainStorageError(status: status) }
  }
  public func delete(account: String) throws {
    let status = SecItemDelete(query(account) as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw KeychainStorageError(status: status)
    }
  }
}
public struct KeychainStorageError: Error, Sendable {
  public let status: OSStatus
  public init(status: OSStatus) { self.status = status }
}

/// The POSIX I/O cause preserves Kotlin IOException's failover classification.
public struct SessionPersistenceError: Error, LocalizedError, CustomNSError, Sendable {
  public let message: String
  public init(_ message: String) { self.message = message }
  public var errorDescription: String? { message }
  public static var errorDomain: String { "Yabai.SessionPersistence" }
  public var errorCode: Int { 1 }
  public var errorUserInfo: [String: Any] {
    [NSLocalizedDescriptionKey: message,
     NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(EIO))]
  }
}

// Credential-store wrappers share one flow. Keep its coordination state only as long
// as that flow lives. A password sign-in waits for a commit, never for a network call.
private final class SessionWrites<Session: Equatable & Sendable>: Sendable {
  let commit = AsyncMutex()
  let renewal = AsyncMutex()
  // Recognise a pair actually rotated by us, including successive renewals in a batch.
  // Direct sign-in and clear invalidate this record on the serial Keychain queue.
  let rotation = Mutex<(initial: Session, previous: Session, latest: Session)?>(nil)
}

private let stores = Mutex(NSMapTable<AnyObject, AnyObject>.weakToStrongObjects())
private func writes<S>(for flow: CurrentValueFlow<S?>) -> SessionWrites<S> {
  stores.withLock { stores in
    if let existing = stores.object(forKey: flow) as? SessionWrites<S> { return existing }
    let writes = SessionWrites<S>()
    stores.setObject(writes, forKey: flow)
    return writes
  }
}
private let mayCommitSession = TaskLocal<(@Sendable () -> Bool)?>(wrappedValue: nil)

package protocol MutableActiveAddress: StoredSourceSession {
  var activeBaseUrl: String? { get set }
}

private func keepingAddress<S: StoredSourceSession>(_ session: S, of current: S) -> S? {
  guard var copy = session as? any MutableActiveAddress else { return nil }
  copy.activeBaseUrl = current.activeBaseUrl
  return copy as? S
}

extension SourceSessionStore {
  package func afterRenewal(_ session: Session) -> Session {
    guard let rotation = writes(for: sessionFlow).rotation.withLock({ $0 }),
          rotation.initial == session || rotation.previous == session,
          sessionFlow.value == rotation.latest else { return session }
    return rotation.latest
  }

  @discardableResult
  package func update(for session: Session, _ change: @Sendable (Session) -> Session?) async throws -> Session? {
    guard sessionFlow.value == session else { return nil }
    guard let next = change(session) else { return session }
    return try await commit(next, replacing: session)
  }

  @discardableResult
  package func update(
    for session: Session, rotating: Bool = true, _ change: @Sendable (Session) async throws -> Session?
  ) async throws -> Session? {
    try await writes(for: sessionFlow).renewal.withLock {
      let original = storedSnapshot(for: session)
      let expected = afterRenewal(original)
      // A late failover must not undo the network change kept by a renewal.
      if !rotating, expected.activeBaseUrl.map(textKey) != original.activeBaseUrl.map(textKey) { return nil }
      guard sessionFlow.value == expected else { return nil }
      guard let next = try await change(expected) else { return expected }
      return try await commit(next, replacing: expected, rotated: rotating)
    }
  }

  // Once a server has rotated the pair, finish both the lock acquisition and the
  // Keychain write before reporting cancellation to the caller.
  @discardableResult
  package func commit(_ next: Session, replacing expected: Session, rotated: Bool = false) async throws -> Session? {
    let state = writes(for: sessionFlow)
    @Sendable func write() async throws -> Session? {
      try await state.commit.withLock {
        guard let current = sessionFlow.value else { return nil }
        let value: Session
        if current == expected {
          value = next
        } else {
          // A network change can clear the preferred address while the server rotates
          // the pair. Every other field, including the old credentials, must still match.
          guard rotated, keepingAddress(expected, of: current) == current,
                let merged = keepingAddress(next, of: current) else { return nil }
          value = merged
        }
        try await mayCommitSession.withValue({ sessionFlow.value == current }) { try await save(session: value) }
        guard sessionFlow.value == value else { return nil }
        if rotated {
          state.rotation.withLock {
            let initial = $0?.latest == expected ? $0?.initial ?? expected : expected
            $0 = (initial, expected, value)
          }
        }
        return value
      }
    }
    guard rotated else { return try await write() }
    let saved = try await Task { try await write() }.value
    try Task.checkCancellation()
    return saved
  }
}

public final class KeychainSourceSessionStore<Session: Equatable & Sendable>: Sendable {
  public let sessionFlow: CurrentValueFlow<Session?>
  private let storage: any SessionSecureStorage
  private let account: String
  private let saveErrorMessage: String
  private let clearErrorMessage: String
  private let writeSession: @Sendable (Session) -> [String: String?]
  private let ioQueue = DispatchQueue(label: "yabai.credentials.io", qos: .utility)

  public init(
    storage: any SessionSecureStorage, account: String,
    saveErrorMessage: String, clearErrorMessage: String,
    readSession: (_ decrypt: (String) -> String?) throws -> Session?,
    writeSession: @escaping @Sendable (Session) -> [String: String?]
  ) {
    self.storage = storage
    self.account = account
    self.saveErrorMessage = saveErrorMessage
    self.clearErrorMessage = clearErrorMessage
    self.writeSession = writeSession
    let loaded: Session?
    do {
      let fields = try storage.read(account: account).map {
        try JSONDecoder().decode([String: String].self, from: $0)
      } ?? [:]
      loaded = try readSession { fields[$0] }
    } catch {
      Logger(subsystem: "yabai", category: "UnifiedReaderCredentials")
        .warning("Unable to read the saved sign-in; keeping it for the next start.")
      loaded = nil
    }
    sessionFlow = CurrentValueFlow(loaded)
  }
  public func save(session: Session) async throws {
    if let mayCommit = mayCommitSession.get() {
      try await write(session, mayCommit: mayCommit)
    } else {
      try await writes(for: sessionFlow).commit.withLock { [self] in
        try await write(session, mayCommit: nil)
      }
    }
  }
  private func write(_ session: Session, mayCommit: (@Sendable () -> Bool)?) async throws {
    try await performIO(message: saveErrorMessage) { [self] in
      guard mayCommit?() != false else { return }
      let fields = writeSession(session).compactMapValues { $0 }
      try storage.write(account: account, data: JSONEncoder().encode(fields))
      if mayCommit == nil { writes(for: sessionFlow).rotation.withLock { $0 = nil } }
      sessionFlow.set(session)
    }
  }
  public func clear() async throws {
    let state = writes(for: sessionFlow)
    try await state.commit.withLock { [self] in
      try await performIO(message: clearErrorMessage) { [self] in
        try storage.delete(account: account)
        state.rotation.withLock { $0 = nil }
        sessionFlow.set(nil)
      }
    }
  }
  private func performIO(message: String, operation: @escaping @Sendable () throws -> Void) async throws {
    try Task.checkCancellation()
    do {
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
        ioQueue.async {
          do { try operation(); continuation.resume() }
          catch is CancellationError { continuation.resume(throwing: CancellationError()) }
          catch { continuation.resume(throwing: SessionPersistenceError(message)) }
        }
      }
    } catch {
      // The dispatch queue has no task context; check cancellation back in the caller's task.
      try Task.checkCancellation()
      throw error
    }
    try Task.checkCancellation()
  }
}
