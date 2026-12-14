import CoreModel

internal func drawerOrderSummary(_ sourceOrder: [SourceType]) -> String {
  sourceOrder.isEmpty
    ? "The order of your sources" : sourceOrder.map { $0.displayName() }.joined(separator: ", ")
}

internal func filterChipsSummary(
  _ sourceOrder: [SourceType], _ filterPanelsBySource: [SourceType: [LibraryFilterPanel]]
) -> String {
  (sourceOrder.isEmpty ? SourceType.allCases : sourceOrder).map { source in
    let count = resolveLibraryFilterPanels(
      sourceType: source, preferredPanels: filterPanelsBySource[source]
    ).count
    return "\(count) in \(source.displayName())"
  }.joined(separator: ", ")
}
