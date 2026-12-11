import CoreModel
import Foundation

extension String {
  public func toSafeFileSegment() -> String {
    let allowed = CharacterSet(
      charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-")
    return unicodeScalars.map { allowed.contains($0) ? String($0) : "_" }.joined()
  }
  public func toStableCacheHashSegment() -> String {
    Array(Array(utf8).sha256().prefix(8)).toLowerHex()
  }
  fileprivate func toCoverCacheIdentity() -> String {
    guard var uri = RemoteURI(self) else { return self }
    uri.query = uri.query.flatMap { query in
      nonblank(
        query.components(separatedBy: "&").filter {
          !textEquals(rootLower($0.components(separatedBy: "=").first ?? ""), "apikey")
        }.joined(separator: "&"))
    }
    return uri.rendered() ?? self
  }
}
extension ReadableItem {
  public func coverIdentityFileSegment() -> String? { coverIdentityFileSegment(coverUrl: coverUrl) }
  public func coverIdentityFileSegment(coverUrl: String?) -> String? {
    nonblank(coverUrl).map { "cover-" + $0.toCoverCacheIdentity().toStableCacheHashSegment() }
  }
  public func alternateAddressCoverCacheFileNames(
    extension fileExtension: String, session: (any StoredSourceSession)?,
    cacheFileName: (ReadableItem, String, String?) -> String
  ) -> [String] {
    guard let original = nonblank(coverUrl), let session, session.sourceType == sourceType else {
      return []
    }
    let baseName = cacheFileName(self, fileExtension, original)
    var names = ModelStringSet()
    for base in session.baseUrlCandidates() {
      guard
        let candidate = rewriteRemoteAssetUrlForServerAddress(
          url: original, session: session, targetBaseUrl: base),
        !textEquals(candidate, original)
      else { continue }
      let name = cacheFileName(self, fileExtension, candidate)
      if !textEquals(name, baseName) { names.insert(name) }
    }
    return Array(names)
  }
}

extension ReadableItem {
  public func remoteCacheFileName(extension fileExtension: String) -> String {
    remoteCacheFileName(extension: fileExtension, coverUrl: coverUrl, fileKey: remoteFileType)
  }
  public func remoteCacheFileName(extension fileExtension: String, coverUrl: String?) -> String {
    remoteCacheFileName(extension: fileExtension, coverUrl: coverUrl, fileKey: remoteFileType)
  }
  public func remoteCacheFileName(extension fileExtension: String, fileKey: String?) -> String {
    remoteCacheFileName(extension: fileExtension, coverUrl: coverUrl, fileKey: fileKey)
  }
  public func remoteCacheFileName(
    extension fileExtension: String, coverUrl: String?, fileKey: String?
  ) -> String {
    [
      id.toSafeFileSegment(), fileKey?.toSafeFileSegment(),
      coverIdentityFileSegment(coverUrl: coverUrl),
    ]
    .compactMap { $0 }.joined(separator: "-") + "." + fileExtension
  }
  public func remoteLegacyCacheFileNames(
    extension fileExtension: String, session: (any StoredSourceSession)? = nil
  ) -> [String] {
    remoteLegacyCacheFileNames(extension: fileExtension, session: session, fileKey: remoteFileType)
  }
  public func remoteLegacyCacheFileNames(
    extension fileExtension: String, session: (any StoredSourceSession)? = nil, fileKey: String?
  ) -> [String] {
    let alternate = alternateAddressCoverCacheFileNames(extension: fileExtension, session: session)
    { item, ext, cover in
      item.remoteCacheFileName(extension: ext, coverUrl: cover, fileKey: fileKey)
    }
    if coverIdentityFileSegment() != nil { return alternate }
    return alternate + [
      [id.toSafeFileSegment(), fileKey?.toSafeFileSegment()].compactMap { $0 }.joined(
        separator: "-") + "." + fileExtension
    ]
  }
}
