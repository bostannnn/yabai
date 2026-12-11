// Port of SourceOrder.kt.
extension Sequence where Element == SourceType {
  public func inRailOrder(_ sourceOrder: [SourceType]) -> [SourceType] {
    ModelOrderedSet(self).sorted { left, right in
      let leftIndex = sourceOrder.firstIndex(of: left) ?? Int.max
      let rightIndex = sourceOrder.firstIndex(of: right) ?? Int.max
      if leftIndex != rightIndex { return leftIndex < rightIndex }
      return (SourceType.allCases.firstIndex(of: left) ?? Int.max)
        < (SourceType.allCases.firstIndex(of: right) ?? Int.max)
    }
  }
}
