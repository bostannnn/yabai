import CoreModel

extension JournalStats {
  internal func withSourceOrder(_ sourceOrder: [SourceType]) -> Self {
    var result = self
    result.sourceCounts = ModelOrderedMap(
      sourceCounts.keys.inRailOrder(sourceOrder).compactMap { source in
        sourceCounts[source].map { (source, $0) }
      })
    return result
  }
}
