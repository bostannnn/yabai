import CoreModel

public enum SettingsPage: Hashable, Sendable {
  case theme
  case source(SourceType)
  case filterChips, tags, drawerOrder, syncStatus, translation, licenses
  case license(String)

  public var key: String {
    switch self {
    case .theme: "theme"
    case .source(let source): "source:" + source.rawValue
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
    if case .license = self { return .licenses }
    return nil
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
      let name = String(decoding: key.utf16.dropFirst(7), as: UTF16.self)
      return SourceType.allCases.first { textEquals($0.rawValue, name) }.map(SettingsPage.source)
    }
    return nil
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { textEquals(lhs.key, rhs.key) }
  public func hash(into hasher: inout Hasher) { hasher.combine(textKey(key)) }
}
