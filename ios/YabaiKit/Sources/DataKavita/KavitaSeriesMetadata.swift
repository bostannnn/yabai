import CoreModel
import CoreNetwork
// Port of KavitaSeriesMetadata.kt.
import Foundation

public struct KavitaSeriesMetadata: Hashable, Sendable, ModelCopying {
  public var `summary`: String?
  public var `genres`: [String]
  public var `tags`: [String]
  public var `writers`: [String]
  public var `pencillers`: [String]
  public var `publishers`: [String]
  public var `languages`: [String]
  public init(
    summary: String? = nil, genres: [String] = [], tags: [String] = [], writers: [String] = [],
    pencillers: [String] = [], publishers: [String] = [], languages: [String] = []
  ) {
    self.`summary` = `summary`
    self.`genres` = `genres`
    self.`tags` = `tags`
    self.`writers` = `writers`
    self.`pencillers` = `pencillers`
    self.`publishers` = `publishers`
    self.`languages` = `languages`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`summary`.map(textKey) == rhs.`summary`.map(textKey)
      && lhs.`genres`.map(textKey) == rhs.`genres`.map(textKey)
      && lhs.`tags`.map(textKey) == rhs.`tags`.map(textKey)
      && lhs.`writers`.map(textKey) == rhs.`writers`.map(textKey)
      && lhs.`pencillers`.map(textKey) == rhs.`pencillers`.map(textKey)
      && lhs.`publishers`.map(textKey) == rhs.`publishers`.map(textKey)
      && lhs.`languages`.map(textKey) == rhs.`languages`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`summary`.map(textKey))
    hasher.combine(self.`genres`.map(textKey))
    hasher.combine(self.`tags`.map(textKey))
    hasher.combine(self.`writers`.map(textKey))
    hasher.combine(self.`pencillers`.map(textKey))
    hasher.combine(self.`publishers`.map(textKey))
    hasher.combine(self.`languages`.map(textKey))
  }
}

public struct KavitaSeriesMetadataDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `summary`: String?
  public var `genres`: [KavitaGenreTagDto]?
  public var `tags`: [KavitaTagDto]?
  public var `writers`: [KavitaPersonDto]?
  public var `pencillers`: [KavitaPersonDto]?
  public var `publishers`: [KavitaPersonDto]?
  public var `language`: String?
  public init(
    summary: String? = nil, genres: [KavitaGenreTagDto]? = nil, tags: [KavitaTagDto]? = nil,
    writers: [KavitaPersonDto]? = nil, pencillers: [KavitaPersonDto]? = nil,
    publishers: [KavitaPersonDto]? = nil, language: String? = nil
  ) {
    self.`summary` = `summary`
    self.`genres` = `genres`
    self.`tags` = `tags`
    self.`writers` = `writers`
    self.`pencillers` = `pencillers`
    self.`publishers` = `publishers`
    self.`language` = `language`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("summary", try `summary`.map { try $0.kavitaWireJSON() }),
      ("genres", try `genres`.map { try $0.kavitaWireJSON() }),
      ("tags", try `tags`.map { try $0.kavitaWireJSON() }),
      ("writers", try `writers`.map { try $0.kavitaWireJSON() }),
      ("pencillers", try `pencillers`.map { try $0.kavitaWireJSON() }),
      ("publishers", try `publishers`.map { try $0.kavitaWireJSON() }),
      ("language", try `language`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`summary`.map(textKey) == rhs.`summary`.map(textKey)
      && lhs.`genres` == rhs.`genres`
      && lhs.`tags` == rhs.`tags`
      && lhs.`writers` == rhs.`writers`
      && lhs.`pencillers` == rhs.`pencillers`
      && lhs.`publishers` == rhs.`publishers`
      && lhs.`language`.map(textKey) == rhs.`language`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`summary`.map(textKey))
    hasher.combine(self.`genres`)
    hasher.combine(self.`tags`)
    hasher.combine(self.`writers`)
    hasher.combine(self.`pencillers`)
    hasher.combine(self.`publishers`)
    hasher.combine(self.`language`.map(textKey))
  }
}

extension KavitaSeriesEntry {
  public func withMetadata(_ metadata: KavitaSeriesMetadata) -> Self {
    copy { r in
      r.genres = plusDistinct(genres, metadata.genres)
      r.tags = plusDistinct(tags, metadata.tags)
      r.writers = plusDistinct(writers, metadata.writers)
      r.pencillers = plusDistinct(pencillers, metadata.pencillers)
      r.publishers = plusDistinct(publishers, metadata.publishers)
      r.languages = plusDistinct(languages, metadata.languages)
    }
  }
}
extension KavitaSeriesMetadataDto {
  public func toMetadata() -> KavitaSeriesMetadata {
    KavitaSeriesMetadata(
      summary: nonblank(summary), genres: facetNames(genres), tags: tagNames(tags),
      writers: personNames(writers), pencillers: personNames(pencillers),
      publishers: personNames(publishers), languages: languageFacetNames(language))
  }
}
func plusDistinct(_ first: [String], _ other: [String]) -> [String] {
  distinctBy(first + other) { textKey(rootLower($0)) }
}
