import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureReaderCore
import Foundation

func pushDirtyGrimmoryProgress(
  api: any GrimmoryApi, initialAccessToken: String, initialRefreshToken: String?,
  items: [ReadableItem], readerSessionStore: any ReaderSessionStore
) async throws -> GrimmoryTokenRefreshResult<[any Error]> {
  let tokens = RefreshingTokens(
    accessToken: initialAccessToken, refreshToken: initialRefreshToken, renewal: api.tokenRenewal)
  let itemsById = ModelStringMap(items.map { ($0.id, $0) })
  let failures = try await pushDirtyProgress(readerSessionStore: readerSessionStore) { progress in
    guard let item = itemsById[progress.itemId], let id = item.remoteId else { return .leave }
    let update: GrimmoryProgressUpdate?
    if progress.isExplicitUnreadReset {
      update = nil
    } else {
      update = progress.toGrimmoryProgressUpdate(
        item: item,
        pageCount: readerSessionStore.getSession(item: item)?.pageCount ?? item.pageCount)
      if update == nil { return .leave }
    }
    return .push(push: {
      try await tokens.run { token in
        let remote = try await api.getBookEntry(accessToken: token, bookId: id)?.progress
        if let newer = progress.newerServerCopy(remote: remote) {
          return .serverNewer(serverCopy: newer)
        }
        try Task.checkCancellation()
        guard readerSessionStore.getProgress(item: item) == progress else { return .skipped }
        if let update {
          try await api.updateProgress(accessToken: token, progress: update)
        } else {
          try await api.resetBookProgress(accessToken: token, bookId: id)
        }
        return .pushed
      }
    })
  }
  return tokens.result(value: failures)
}

extension ReaderProgressSnapshot {
  func toReaderLocator() -> ReaderLocator {
    ReaderLocator(locatorType: locatorType, page: page, cfi: cfi, percent: percent)
  }

  func toGrimmoryProgressUpdate(item: ReadableItem) -> GrimmoryProgressUpdate? {
    toGrimmoryProgressUpdate(item: item, pageCount: item.pageCount)
  }

  func toGrimmoryProgressUpdate(item: ReadableItem, pageCount: Int?) -> GrimmoryProgressUpdate? {
    guard let id = item.remoteId else { return nil }
    let epub: GrimmoryEpubPosition?
    let position: String?
    if item.format == .EPUB {
      epub = toGrimmoryEpubPosition() ?? percent.map { _ in GrimmoryEpubPosition() }
      guard let epub else { return nil }
      position = epub.cfi
    } else {
      epub = nil
      switch locatorType {
      case .CFI: position = cfi
      case .PAGE: position = page.map { String(max(1, Int32(truncatingIfNeeded: $0) &+ 1)) }
      case .PERCENT: position = percent.map { String(kotlinInt(clamped($0, 0, 1) * 100)) }
      }
      if position == nil { return nil }
    }
    return GrimmoryProgressUpdate(
      bookId: id, bookFileId: item.remoteFileId,
      bookType: item.remoteFileType ?? item.format.rawValue,
      positionData: position, positionHref: epub?.href,
      percent: percent ?? pagePercent(pageCount) ?? 0,
      contentSourceProgressPercent: epub?.chapterProgressPercent, isFinished: isFinished,
      updatedAtEpochMillis: updatedAtEpochMillis)
  }

  private func pagePercent(_ count: Int?) -> Double? {
    guard locatorType == .PAGE, let page, let count, count > 0 else { return nil }
    return clamped(Double(Int32(truncatingIfNeeded: page) &+ 1) / Double(count), 0, 1)
  }

  // A non-CFI position is interpreted as a file path by the web reader.
  private func toGrimmoryEpubPosition() -> GrimmoryEpubPosition? {
    guard locatorType == .CFI, let serialized = cfi.map(trimmed), !serialized.isEmpty else {
      return nil
    }
    if !literalPrefix(serialized, "{") {
      return GrimmoryEpubPosition(cfi: literalPrefix(serialized, "epubcfi(") ? serialized : nil)
    }
    guard
      let locator = try? JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    else { return nil }
    let locations = locator["locations"] as? [String: Any]
    let fragments = locations?["fragments"] as? [Any] ?? []
    let path = (locator["href"] as? String).map {
      String(decoding: $0.utf16.prefix { $0 != 35 }, as: UTF16.self)
    }
    let progression: Double?
    if let number = locations?["progression"] as? NSNumber {
      progression = CFGetTypeID(number) == CFBooleanGetTypeID() ? nil : number.doubleValue
    } else {
      progression = (locations?["progression"] as? String).flatMap { Double(trimmed($0)) }
    }
    return GrimmoryEpubPosition(
      cfi: fragments.compactMap { $0 as? String }.first { literalPrefix($0, "epubcfi(") },
      href: nonblank(path).map(decodedHref),
      chapterProgressPercent: progression.flatMap { (0...1).contains($0) ? $0 * 100 : nil })
  }
}

// Android decodes percent escapes after stripping the anchor and leaves literal plus signs alone.
private func decodedHref(_ path: String) -> String {
  if let decoded = path.removingPercentEncoding { return decoded }
  // Recover invalid UTF-8 with replacement characters, including an incomplete escape.
  let escaped = path.replacingOccurrences(of: "+", with: "%2B", options: .literal)
    .replacingOccurrences(
      of: "%(?![0-9a-fA-F]{2})[0-9a-fA-F]?", with: "�", options: .regularExpression)
  return (try? formDecode(escaped)) ?? path
}

private struct GrimmoryEpubPosition: Hashable, Sendable {
  var cfi: String?
  var href: String?
  var chapterProgressPercent: Double?
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.cfi.map(textKey) == rhs.cfi.map(textKey) && lhs.href.map(textKey) == rhs.href.map(textKey)
      && lhs.chapterProgressPercent?.bitPattern == rhs.chapterProgressPercent?.bitPattern
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(cfi.map(textKey))
    hasher.combine(href.map(textKey))
    hasher.combine(chapterProgressPercent?.bitPattern)
  }
}
