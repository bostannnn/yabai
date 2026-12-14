import CoreCommon
import CoreModel
import Foundation
import Synchronization

public struct DeepLState: Hashable, Sendable, ModelCopying {
  public var hasKey: Bool
  public var keyHint: String?
  public var isFree: Bool
  public var usage: DeepLUsage?
  public var loaded: Bool
  public init(
    hasKey: Bool = false, keyHint: String? = nil, isFree: Bool = false, usage: DeepLUsage? = nil,
    loaded: Bool = false
  ) {
    self.hasKey = hasKey
    self.keyHint = keyHint
    self.isFree = isFree
    self.usage = usage
    self.loaded = loaded
  }
  public static func == (a: Self, b: Self) -> Bool {
    a.hasKey == b.hasKey && a.keyHint.map(textKey) == b.keyHint.map(textKey) && a.isFree == b.isFree
      && a.usage == b.usage && a.loaded == b.loaded
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(hasKey)
    hasher.combine(keyHint.map(textKey))
    hasher.combine(isFree)
    hasher.combine(usage)
    hasher.combine(loaded)
  }
  fileprivate func withKey(_ key: String) -> Self {
    copy {
      $0.hasKey = true
      $0.keyHint = DeepLAccount.keyHint(key)
      $0.isFree = DeepLClient.isFreeKey(key)
      $0.loaded = true
    }
  }
}
public final class DeepLAccount: Sendable {
  private let client: DeepLClient
  private let keyStore: any DeepLKeyStore
  private let scope: TaskScope
  private let onPicked: @Sendable (TranslationProvider) async throws -> Void
  private let key = Mutex<String?>(nil)
  public let state = CurrentValueFlow(DeepLState())
  public init(
    client: DeepLClient, keyStore: any DeepLKeyStore, scope: TaskScope,
    onPicked: @escaping @Sendable (TranslationProvider) async throws -> Void
  ) {
    self.client = client
    self.keyStore = keyStore
    self.scope = scope
    self.onPicked = onPicked
  }
  func start() {
    scope.launch { [self] in
      for try await saved in keyStore.key {
        try Task.checkCancellation()
        key.withLock { key in
          key = saved
          state.update { value in value = saved.map(value.withKey) ?? DeepLState(loaded: true) }
        }
      }
    }
  }
  public func saveKey(_ key: String) async throws -> DeepLFailure? {
    do { return try await checkAndSaveKey(key) } catch let failure as KeyWriteFailure {
      throw failure.underlying
    }
  }

  // The dialog needs to distinguish a failed write from usage decoding or provider selection.
  struct KeyWriteFailure: Error { let underlying: any Error }

  func checkAndSaveKey(_ key: String) async throws -> DeepLFailure? {
    let value = trimmed(key)
    let usage: DeepLUsage
    do { usage = try await client.usage(key: value) } catch let error as DeepLException {
      try Task.checkCancellation()
      return error.failure
    }
    do { try await keyStore.save(key: value) } catch {
      try Task.checkCancellation()
      if isCancellation(error) { throw error }
      throw KeyWriteFailure(underlying: error)
    }
    self.key.withLock { key in
      key = value
      state.set(DeepLState().withKey(value).copy { $0.usage = usage })
    }
    try await onPicked(.DeepL)
    return nil
  }
  public func removeKey() {
    scope.launch { [self] in
      try await keyStore.clear()
      key.withLock { key in
        key = nil
        state.set(DeepLState(loaded: true))
      }
      try await onPicked(.Device)
    }
  }
  public func refreshUsage() {
    guard let saved = key.withLock({ $0 }) else { return }
    scope.launch { [self] in
      let result = try await runSuspendCatching {
        do { return try await client.usage(key: saved) } catch {
          try Task.checkCancellation()
          throw error
        }
      }
      guard case .success(let usage) = result else { return }
      state.update { $0.usage = usage }
    }
  }
  func translate(texts: [String], from: String, to: String, context: String?) async throws
    -> [String]
  {
    guard let saved = key.withLock({ $0 }) else {
      throw DeepLException(.KeyRefused, message: "No DeepL key")
    }
    return try await client.translate(
      key: saved, texts: texts, from: from, to: to, context: context)
  }
  public static func keyHint(_ key: String) -> String {
    "••••" + String(decoding: key.utf16.suffix(DeepLClient.isFreeKey(key) ? 7 : 4), as: UTF16.self)
  }
}
