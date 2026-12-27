import CoreModel

/// Queued issues still count until their files arrive. A reread needs the whole series.
public func librarySeriesMissing(
  issues: [ReadableItem], progress: ModelStringMap<ItemProgressSummary>, onDevice: ModelStringSet
) -> [ReadableItem] {
  let unread = issues.filter { progress[$0.id]?.isComplete != true }
  return (unread.isEmpty ? issues : unread).filter { !onDevice.contains($0.id) }
}
