import CoreModel
import Foundation
import Synchronization

public protocol StoredSourceSession: Equatable, Sendable {
  var sourceType: SourceType { get }
  var displayName: String { get }
  var baseUrl: String { get }
  var backupBaseUrl: String? { get }
  var activeBaseUrl: String? { get }
  var username: String { get }
}
public protocol AddressedSession: StoredSourceSession {
  func withActiveBaseUrl(_ activeBaseUrl: String) -> Self
}
public protocol SourceSessionStore<Session>: Sendable {
  associatedtype Session: StoredSourceSession
  var sessionFlow: CurrentValueFlow<Session?> { get }
  func save(session: Session) async throws
  func clear() async throws
}
extension SourceSessionStore {
  public func activeSessionFor(item: ReadableItem) -> Session? {
    sessionFlow.value.flatMap { $0.sourceType == item.sourceType ? $0 : nil }
  }
}
extension StoredSourceSession {
  public func matchesServerIdentity(baseUrl: String, backupBaseUrl: String?, username: String) -> Bool {
    guard textEquals(self.username, username) else { return false }
    let requested = ModelStringSet([baseUrl] + [nonblank(backupBaseUrl)].compactMap { $0 })
    return configuredBaseUrlCandidates().contains { requested.contains($0) }
  }
  public func configuredBaseUrlCandidates() -> [String] {
    Array(ModelStringSet([baseUrl] + [nonblank(backupBaseUrl)].compactMap { $0 }))
  }
  public func baseUrlCandidates() -> [String] {
    Array(ModelStringSet([nonblank(activeBaseUrl)].compactMap { $0 } + configuredBaseUrlCandidates()))
  }
}
extension Array where Element == ReadableItem {
  public func forSource(_ sourceType: SourceType) -> [ReadableItem] { filter { $0.sourceType == sourceType } }
}
