import CoreModel

/// What a connected server's page opens, each as a page of its own.
public enum SourceTopic: String, CaseIterable, Hashable, Sendable {
  case account = "source_account"
  case covers = "source_covers"
  case readingDefaults = "source_defaults"

  public var key: String { rawValue }
  public var title: String {
    switch self {
    case .account: "Edit account"
    case .covers: "Cached covers"
    case .readingDefaults: "Reading defaults"
    }
  }
}

public enum SettingsPage: Hashable, Sendable {
  case theme
  case source(SourceType)
  case sourceDetail(SourceType, SourceTopic)
  case filterChips, tags, drawerOrder, syncStatus, translation, licenses
  case license(String)

  public var key: String {
    switch self {
    case .theme: "theme"
    case .source(let source): "source:" + source.rawValue
    case .sourceDetail(let source, let topic): topic.key + ":" + source.rawValue
    case .filterChips: "filter_chips"
    case .tags: "tags"
    case .drawerOrder: "drawer_order"
    case .syncStatus: "sync_status"
    case .translation: "translation"
    case .licenses: "licenses"
    case .license(let name): "license:" + name
    }
  }
  public var title: String {
    switch self {
    case .theme: "Theme"
    case .source(let source): source.displayName()
    case .sourceDetail(_, let topic): topic.title
    case .filterChips: "Filter chips"
    case .tags: "Tags"
    case .drawerOrder: "Source order"
    case .syncStatus: "Reading progress sync"
    case .translation: "Translation"
    case .licenses: "Open-source licenses"
    case .license(let name): name
    }
  }
  public var parent: SettingsPage? {
    switch self {
    case .license: .licenses
    case .sourceDetail(let source, _): .source(source)
    default: nil
    }
  }
  public static func fromKey(_ key: String?) -> SettingsPage? {
    guard let key, !key.isEmpty else { return nil }
    let pages: [SettingsPage] = [
      .theme, .filterChips, .tags, .drawerOrder, .syncStatus, .translation, .licenses,
    ]
    if let page = pages.first(where: { textEquals($0.key, key) }) { return page }
    if literalPrefix(key, "license:") {
      return .license(String(decoding: key.utf16.dropFirst(8), as: UTF16.self))
    }
    if literalPrefix(key, "source:") {
      return source(in: key, after: "source:").map(SettingsPage.source)
    }
    guard let topic = SourceTopic.allCases.first(where: { literalPrefix(key, $0.key + ":") }) else { return nil }
    return source(in: key, after: topic.key + ":").map { .sourceDetail($0, topic) }
  }
  private static func source(in key: String, after prefix: String) -> SourceType? {
    let name = String(decoding: key.utf16.dropFirst(prefix.utf16.count), as: UTF16.self)
    return SourceType.allCases.first { textEquals($0.rawValue, name) }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { textEquals(lhs.key, rhs.key) }
  public func hash(into hasher: inout Hasher) { hasher.combine(textKey(key)) }
}
