import CoreModel
import SwiftUI

public struct FormatReaderFactory<Content: View>: ReaderScreenFactory {
  public let id: String
  public let chrome: ReaderChrome
  private let formats: Set<FormatType>
  private let makeContent:
    (ReadableItem, @escaping @MainActor () -> Void, ReaderNavigationActions) -> Content
  public init(
    id: String, formats: [FormatType], chrome: ReaderChrome,
    @ViewBuilder content:
      @escaping (ReadableItem, @escaping @MainActor () -> Void, ReaderNavigationActions) -> Content
  ) {
    self.id = id
    self.formats = Set(formats)
    self.chrome = chrome
    makeContent = content
  }
  public func supports(item: ReadableItem) -> Bool { formats.contains(item.format) }
  public func content(
    item: ReadableItem, onBack: @escaping @MainActor () -> Void,
    navigationActions: ReaderNavigationActions
  ) -> Content {
    makeContent(item, onBack, navigationActions)
  }
}
@MainActor public func formatReaderFactory<Content: View>(
  formats: [FormatType], chrome: ReaderChrome, id: String? = nil,
  @ViewBuilder content:
    @escaping (ReadableItem, @escaping @MainActor () -> Void, ReaderNavigationActions) -> Content
) -> FormatReaderFactory<Content> {
  .init(
    id: id ?? formats.map(\.rawValue).joined(separator: ",") + chrome.rawValue, formats: formats,
    chrome: chrome, content: content)
}
