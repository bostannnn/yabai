import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

extension Sequence where Element: Hashable {
  func asModelSet() -> Set<Element> { Set(self) }
}
extension Sequence where Element == String {
  func asModelSet() -> ModelStringSet { ModelStringSet(self) }
}
extension Array {
  func only(sourceLocation: SourceLocation = #_sourceLocation) -> Element {
    #expect(count == 1, sourceLocation: sourceLocation)
    return self[0]
  }
}
func libraryTestMillis(
  _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, zone: TimeZone = .gmt
) -> Int64 {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = zone
  return Int64(
    calendar.date(
      from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
      .timeIntervalSince1970 * 1000)
}
extension ModelCopying {
  func withValue<T>(_ block: (Self) throws -> T) rethrows -> T { try block(self) }
}
extension ModelStringMap {
  func onlyKeys(_ keys: ModelStringSet) -> Self {
    Self(filter { keys.contains($0.key) }.map { ($0.key, $0.value) })
  }
}
