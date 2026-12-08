import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryCatalogMetadataEnrichment.kt.

public func enrichGrimmoryJournalCatalogMetadata(
  api: any GrimmoryApi, accessToken: String, entries: [GrimmoryBookCatalogEntry]
) async throws -> [GrimmoryBookCatalogEntry] {
  if entries.isEmpty { return entries }
  let candidates = entries.filter { e in
    e.item.facetMetadata().genres.isEmpty
      && (e.progress != nil || e.personalRating != nil || nonblank(e.dateFinished) != nil
        || nonblank(e.lastReadTime) != nil
        || ["read", "finished", "completed", "complete"].contains(
          e.readStatus.map { rootLower(trimmed($0)) } ?? ""))
  }.prefix(256)
  var enriched = ModelStringMap<GrimmoryBookCatalogEntry>()
  for entry in candidates {
    guard let id = entry.item.remoteId else { continue }
    let detail: GrimmoryBookCatalogEntry?
    do { detail = try await api.getBookEntry(accessToken: accessToken, bookId: id) } catch {
      try rethrowGrimmoryCancellationOrUnauthorized(error)
      continue
    }
    guard let detail, !detail.item.facetMetadata().genres.isEmpty else { continue }
    enriched[entry.item.id] = entry.copy { $0.item = detail.item }
  }
  return entries.map { enriched[$0.item.id] ?? $0 }
}
