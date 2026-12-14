import CoreModel
import DataRepository

extension ReadableItem {
  public func grimmoryCacheFileName(extension ext: String) -> String {
    grimmoryCacheFileName(extension: ext, coverUrl: coverUrl)
  }
  public func grimmoryCacheFileName(extension ext: String, coverUrl: String?) -> String {
    remoteCacheFileName(extension: ext, coverUrl: coverUrl, fileKey: remoteFileId)
  }
  public func grimmoryLegacyCacheFileNames(
    extension ext: String, session: (any StoredSourceSession)? = nil
  ) -> [String] {
    remoteLegacyCacheFileNames(extension: ext, session: session, fileKey: remoteFileId)
  }
}
