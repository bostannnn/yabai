import CoreModel
import Foundation
import Testing

@testable import CoreCommon
@testable import FeatureLibrary

let libraryTestLocale = Locale(identifier: "en_US")
enum LibraryTestFailure: Error { case timeout, ended }
func libraryFirst<Value: Equatable & Sendable>(
  _ flow: CurrentValueFlow<Value>, where predicate: @escaping @Sendable (Value) -> Bool
) async throws -> Value {
  try await withThrowingTaskGroup(of: Value.self) { group in
    group.addTask {
      for try await value in flow { if predicate(value) { return value } }
      throw LibraryTestFailure.ended
    }
    group.addTask {
      try await Task.sleep(for: .seconds(30))
      throw LibraryTestFailure.timeout
    }
    defer { group.cancelAll() }
    guard let value = try await group.next() else { throw LibraryTestFailure.ended }
    return value
  }
}
func libraryAssertEqual<T: Equatable>(
  _ expected: T, _ actual: T, sourceLocation: SourceLocation = #_sourceLocation
) { #expect(expected == actual, sourceLocation: sourceLocation) }
func libraryAssertEqual<T: Equatable>(
  _ expected: T, _ actual: T?, sourceLocation: SourceLocation = #_sourceLocation
) { #expect(actual == expected, sourceLocation: sourceLocation) }
func libraryAssertEqual<T: BinaryFloatingPoint>(
  _ expected: T, _ actual: T, _ accuracy: T, sourceLocation: SourceLocation = #_sourceLocation
) { #expect(abs(expected - actual) <= accuracy, sourceLocation: sourceLocation) }
func libraryAssertNil<T>(_ value: T?, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(value == nil, sourceLocation: sourceLocation)
}

final class LibraryStoreFixture: Sendable {
  let suite = "library-browse-test-\(UUID().uuidString)"
  let startupSuite = "library-browse-startup-test-\(UUID().uuidString)"
  let scope = TaskScope()
  var dataStore: UserDefaultsPreferencesDataStore {
    UserDefaultsPreferencesDataStore(suiteName: suite)
  }
  var startup: UserDefaultsStartupPreferences {
    UserDefaultsStartupPreferences(suiteName: startupSuite)
  }
  func readyStore() async throws -> UserDefaultsLibraryBrowsePreferencesStore {
    // A non-default startup sentinel makes observing the real DataStore's first read explicit.
    writeStartupLibraryBrowsePreferences(
      startupPreferences: startup, preferences: LibraryBrowsePreferences(coverAsPrinted: true))
    let store = UserDefaultsLibraryBrowsePreferencesStore(
      dataStore: dataStore, startupPreferences: startup, scope: scope)
    _ = try await libraryFirst(store.preferencesFlow) { !$0.coverAsPrinted }
    return store
  }
  func waitForIdle() async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(3))
    while scope.trackedTaskCount > 0 {
      if ContinuousClock.now > deadline { throw LibraryTestFailure.timeout }
      await Task.yield()
    }
  }
  func clean() async {
    scope.cancel()
    while scope.trackedTaskCount > 0 { await Task.yield() }
    UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
    UserDefaults(suiteName: startupSuite)?.removePersistentDomain(forName: startupSuite)
  }
}

func librarySingle<T>(_ values: [T], sourceLocation: SourceLocation = #_sourceLocation) throws -> T
{
  try #require(values.count == 1, sourceLocation: sourceLocation)
  return try #require(values.first, sourceLocation: sourceLocation)
}
