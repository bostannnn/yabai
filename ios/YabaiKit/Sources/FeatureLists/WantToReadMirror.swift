import CoreModel

public protocol ServerWantToRead: Sendable {
  var sourceType: SourceType { get }
  func seriesIdOf(_ item: ReadableItem) -> String?
  func add(seriesIds: ModelStringSet) async throws
  func remove(seriesIds: ModelStringSet) async throws
}
public func wantToReadSeriesChange(
  _ changed: [ReadableItem], added: Bool, remaining: [ReadableItem],
  seriesIdOf: (ReadableItem) -> String?
) -> ModelStringSet {
  let series = ModelStringSet(changed.compactMap(seriesIdOf))
  if added { return series }
  let wanted = ModelStringSet(remaining.compactMap(seriesIdOf))
  return ModelStringSet(series.filter { !wanted.contains($0) })
}
