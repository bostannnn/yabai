import CoreDatabase
import CoreModel
import Foundation

extension DownloadQueueEntryEntity {
  internal func toDomainOrNull() throws -> DownloadEntry? {
    guard let source = SourceType(rawValue: sourceType) else {
      return nil
    }
    guard let items = try decodeQueuedDownloadItemsOrNull(actionItemsEncoded) else { return nil }
    guard let state = DownloadEntryStatus(rawValue: status) else {
      throw DownloadError("Unknown DownloadEntryStatus: \(status)")
    }
    return try DownloadEntry(
      id: id, selectedItemId: selectedItemId, selectedItemTitle: selectedItemTitle,
      sourceType: source, actionItems: items,
      trackedItemIds: ModelStringSet(decodeStringList(trackedItemIdsEncoded)),
      completedItemIds: ModelStringSet(decodeStringList(completedItemIdsEncoded)), status: state,
      currentItemId: currentItemId, currentItemTitle: currentItemTitle, errorMessage: errorMessage,
      createdAtEpochMillis: createdAtEpochMillis, updatedAtEpochMillis: updatedAtEpochMillis,
      completedAtEpochMillis: completedAtEpochMillis)
  }
}
extension DownloadEntry {
  internal func toEntity() -> DownloadQueueEntryEntity {
    DownloadQueueEntryEntity(
      id: id, selectedItemId: selectedItemId, selectedItemTitle: selectedItemTitle,
      sourceType: sourceType.rawValue, actionItemsEncoded: encodeQueuedDownloadItems(actionItems),
      trackedItemIdsEncoded: encodeStringList(Array(trackedItemIds)),
      completedItemIdsEncoded: encodeStringList(Array(completedItemIds)), status: status.rawValue,
      currentItemId: currentItemId, currentItemTitle: currentItemTitle, errorMessage: errorMessage,
      createdAtEpochMillis: createdAtEpochMillis, updatedAtEpochMillis: updatedAtEpochMillis,
      completedAtEpochMillis: completedAtEpochMillis)
  }
}
internal func encodeStringList(_ values: [String]) -> String {
  values.map(encodeStorageToken).joined(separator: ",")
}
internal func decodeStringList(_ value: String) throws -> [String] {
  if nonblank(value) == nil { return [] }
  return try value.components(separatedBy: ",").filter { nonblank($0) != nil }.map(
    decodeStorageToken)
}
private func encodeQueuedDownloadItems(_ items: [QueuedDownloadItem]) -> String {
  items.map { item in
    [
      item.id, item.sourceType.rawValue, item.libraryId, item.remoteId ?? "",
      item.remoteFileId ?? "",
      item.remoteFileType ?? "", item.title, item.formatName, item.pageCount.map(String.init) ?? "",
      item.coverUrl ?? "", item.comicSeries ?? "", item.comicIssueTitle ?? "",
      item.comicVolume ?? "",
      item.comicIssueNumber ?? "",
    ].map(encodeStorageToken).joined(separator: "|")
  }.joined(separator: "\n")
}
private func decodeQueuedDownloadItemsOrNull(_ value: String) throws -> [QueuedDownloadItem]? {
  if nonblank(value) == nil { return [] }
  // Kotlin lineSequence recognizes CRLF, LF and CR only.
  let items: [QueuedDownloadItem?] = try value.replacingOccurrences(
    of: "\r\n", with: "\n", options: .literal
  )
  .replacingOccurrences(of: "\r", with: "\n", options: .literal).components(separatedBy: "\n")
  .filter { nonblank($0) != nil }.map { line in
    let fields = line.components(separatedBy: "|")
    guard fields.count == 9 || fields.count == 14 else {
      throw DownloadError("Unexpected download queue item encoding.")
    }
    guard let source = SourceType(rawValue: try decodeStorageToken(fields[1])) else { return nil }
    let decoded = try fields.map(decodeStorageToken)
    let count: Int?
    if nonblank(decoded[8]) == nil {
      count = nil
    } else if let parsed = kotlinIntOrNull(decoded[8]) {
      count = parsed
    } else {
      throw DownloadError("Invalid page count: \(decoded[8])")
    }
    func optional(_ index: Int) -> String? {
      index < decoded.count ? nonblank(decoded[index]) : nil
    }
    return QueuedDownloadItem(
      id: decoded[0], sourceType: source, libraryId: decoded[2],
      remoteId: optional(3), remoteFileId: optional(4), remoteFileType: optional(5),
      title: decoded[6], formatName: decoded[7], pageCount: count, coverUrl: optional(9),
      comicSeries: optional(10), comicIssueTitle: optional(11), comicVolume: optional(12),
      comicIssueNumber: optional(13))
  }
  return items.contains(where: { $0 == nil }) ? nil : items.compactMap { $0 }
}
private func encodeStorageToken(_ value: String) -> String {
  Data(value.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-", options: .literal)
    .replacingOccurrences(of: "/", with: "_", options: .literal).replacingOccurrences(
      of: "=", with: "", options: .literal)
}
private func decodeStorageToken(_ value: String) throws -> String {
  guard
    value.utf8.allSatisfy({
      (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45
        || $0 == 95 || $0 == 61
    })
  else {
    throw DownloadError("Invalid download queue storage token.")
  }
  var base64 = value.replacingOccurrences(of: "-", with: "+", options: .literal)
    .replacingOccurrences(of: "_", with: "/", options: .literal)
  if !base64.contains("=") {
    base64 += String(repeating: "=", count: (4 - base64.utf8.count % 4) % 4)
  }
  guard let data = Data(base64Encoded: base64) else {
    throw DownloadError("Invalid download queue storage token.")
  }
  return String(decoding: data, as: UTF8.self)
}
