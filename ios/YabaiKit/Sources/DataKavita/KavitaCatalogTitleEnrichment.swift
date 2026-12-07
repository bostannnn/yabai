import CoreModel
import CoreNetwork
// Port of KavitaCatalogTitleEnrichment.kt.
import Foundation

public struct KavitaResolvedSeriesChapter: Hashable, Sendable, ModelCopying {
  public var `chapter`: KavitaChapterDto
  public var `volumeName`: String?
  public init(chapter: KavitaChapterDto, volumeName: String?) {
    self.`chapter` = `chapter`
    self.`volumeName` = `volumeName`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`chapter` == rhs.`chapter`
      && lhs.`volumeName`.map(textKey) == rhs.`volumeName`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`chapter`)
    hasher.combine(self.`volumeName`.map(textKey))
  }
}

extension KavitaSeriesDetailDto {
  func resolvedChapters() -> [KavitaResolvedSeriesChapter] {
    var names = ModelStringMap<String?>()
    for volume in volumes ?? [] { if let id = volume.id { names[String(id)] = .some(volume.name) } }
    return
      ((chapters ?? []) + (specials ?? []) + (storylineChapters ?? [])
      + (volumes ?? []).flatMap { $0.chapters ?? [] }).map { chapter in
        KavitaResolvedSeriesChapter(
          chapter: chapter,
          volumeName: nonblank(chapter.volumeTitle)
            ?? chapter.volumeId.flatMap { names[String($0)] ?? nil })
      }
  }
  func resolveSupplementalChapterInfo(
    maxRequests: Int = Int(Int32.max),
    isolation: isolated (any Actor)? = #isolation,
    fetchChapterInfo: (String) async throws -> KavitaChapterInfoDto
  ) async throws -> ModelStringMap<KavitaChapterInfoDto> {
    var result = ModelStringMap<KavitaChapterInfoDto>()
    let unresolved = distinctBy(
      resolvedChapters().filter { $0.chapter.preferredIssueTitle(volumeName: $0.volumeName) == nil }
    ) { $0.chapter.id }
    for chapter in unresolved.prefix(max(maxRequests, 0)) {
      guard let id = chapter.chapter.id else { continue }
      do { result[String(id)] = try await fetchChapterInfo(String(id)) } catch {
        try rethrowKavitaCancellationOrUnauthorized(error)
      }
    }
    return result
  }
}
func rethrowKavitaCancellationOrUnauthorized(_ error: any Error) throws {
  if error is CancellationError || error is KavitaUnauthorizedException
    || (error as? URLError)?.code == .cancelled
  {
    throw error
  }
  try Task.checkCancellation()
}
