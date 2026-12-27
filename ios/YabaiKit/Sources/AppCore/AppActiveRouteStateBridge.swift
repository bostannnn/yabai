import CoreModel
import FeatureReaderCore

extension AppUiState {
  public func toActiveRouteSnapshot() -> AppActiveRouteSnapshot {
    // Avoid a catalog scan on every state change when the reader is closed.
    let reader = activeReader == nil ? nil : selectedItem
    return AppActiveRouteSnapshot(
      topLevel: topLevel, selectedSource: reader?.sourceType ?? selectedSource,
      selectedSeriesKeys: selectedSeriesKeys, readerItemId: reader?.id,
      readerFormat: reader?.format ?? activeReader, readerFallbackItem: reader)
  }

  public func withActiveRouteSnapshot(_ snapshot: AppActiveRouteSnapshot) -> AppUiState {
    let catalogItem = snapshot.readerItemId.flatMap(itemById)
    let candidate = catalogItem ?? snapshot.readerFallbackItem.flatMap { item in
      snapshot.readerItemId.map { textEquals(item.id, $0) } == true ? item : nil
    }
    let reader = candidate.flatMap { $0.format == snapshot.readerFormat ? $0 : nil }
    var state = self
    state.topLevel = reader == nil ? snapshot.topLevel : .Library
    state.selectedSource = reader?.sourceType ?? (sourceOrder.contains(snapshot.selectedSource)
      ? snapshot.selectedSource : sourceOrder.first ?? SourceType.allCases.first ?? .LOCAL)
    state.selectedItemId = reader?.id
    state.activeReader = reader?.format
    state.selectedReaderOpenMode = .Default
    state.selectedReaderItem = catalogItem == nil ? reader : nil
    state.selectedSeriesKeys = retainedSeriesKeys(
      seriesKeys: snapshot.selectedSeriesKeys, selectedSource: state.selectedSource,
      items: items, hydratedSources: hydratedSources)
    state.readerCompletionState = nil
    return state.withSeriesFiltersApart()
  }

  private func itemById(_ id: String) -> ReadableItem? {
    items.first { textEquals($0.id, id) }
  }
}

func retainedSeriesKeys(
  seriesKeys: ModelOrderedMap<SourceType, String>, selectedSource: SourceType,
  items: [ReadableItem], hydratedSources: ModelOrderedSet<SourceType>
) -> ModelOrderedMap<SourceType, String> {
  guard let key = seriesKeys[selectedSource],
    !hydratedSources.contains(selectedSource)
      || items.contains(where: { $0.sourceType == selectedSource && $0.belongsToSeries(key) })
  else { return [:] }
  return seriesKeys.count == 1 ? seriesKeys : [selectedSource: key]
}
