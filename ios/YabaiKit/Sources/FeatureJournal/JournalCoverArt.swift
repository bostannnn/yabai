import CoreModel

extension JournalItemRef {
  public func toReadableItem() -> ReadableItem {
    ReadableItem(
      id: itemId, sourceType: sourceType, libraryId: libraryId,
      remoteId: remoteItemIdSegment(itemId, sourceType: sourceType), title: displayTitle,
      format: format, kind: itemKind, coverUrl: coverUrl)
  }
}
func remoteItemIdSegment(_ itemId: String, sourceType: SourceType) -> String? {
  let prefix = rootLower(sourceType.rawValue) + ":item:"
  guard literalPrefix(itemId, prefix) else { return nil }
  return nonblank(String(decoding: itemId.utf16.dropFirst(prefix.utf16.count), as: UTF16.self))
}
