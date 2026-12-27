import CoreModel
import Foundation
import Security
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

// All request runners for a source share the same renewal and address lock.
private let sessionLocks = Dictionary(uniqueKeysWithValues: SourceType.allCases.map { ($0, AsyncMutex()) })
// Carry the guard through the credential store wrappers to the serial Keychain queue.
// A direct sign-in or clear can already be queued when the request calls save.
private let mayCommitSession = TaskLocal<(@Sendable () -> Bool)?>(wrappedValue: nil)

extension SourceSessionStore {
  @discardableResult
  package func update(
    for session: Session, _ change: @Sendable (Session) async throws -> Session?
  ) async throws -> Session? {
    guard let lock = sessionLocks[session.sourceType] else { return nil }
    return try await lock.withLock {
      @Sendable func matchingSession() -> Session? {
        guard let current = sessionFlow.value, current.sourceType == session.sourceType else { return nil }
        return current.matchesServerIdentity(
          baseUrl: session.baseUrl, backupBaseUrl: session.backupBaseUrl, username: session.username) ? current : nil
      }
      guard let current = matchingSession() else { return nil }
      guard let next = try await change(current) else { return current }
      guard matchingSession() != nil else { return nil }
      try await mayCommitSession.withValue({ matchingSession() != nil }) { try await save(session: next) }
      return next
    }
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
    let mayCommit = mayCommitSession.get()
    try await performIO(message: saveErrorMessage) { [self] in
      guard mayCommit?() != false else { return }
      let fields = writeSession(session).compactMapValues { $0 }
      try storage.write(account: account, data: JSONEncoder().encode(fields))
      sessionFlow.set(session)
    }
  }
  public func clear() async throws {
    try await performIO(message: clearErrorMessage) { [self] in
      try storage.delete(account: account)
      sessionFlow.set(nil)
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
