import CoreModel
import SwiftUI
import YabaiUI

/// Identity for a provider is explicit: Swift closures have no stable identity. Changing it,
/// the item, URI or attempt cancels the old task before publishing a new document.
public struct ReaderDocumentTaskKey: Hashable, Sendable {
  public let itemID: String
  public let uri: String?
  public let providerID: String
  public let attempt: Int
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.itemID, rhs.itemID) && lhs.uri.map(textKey) == rhs.uri.map(textKey)
      && textEquals(lhs.providerID, rhs.providerID) && lhs.attempt == rhs.attempt
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(itemID))
    hasher.combine(uri.map(textKey))
    hasher.combine(textKey(providerID))
    hasher.combine(attempt)
  }
  public init(itemID: String, uri: String?, providerID: String, attempt: Int) {
    self.itemID = itemID
    self.uri = uri
    self.providerID = providerID
    self.attempt = attempt
  }
}
public struct ReaderDocumentLoader<Content: View>: View {
  let item: ReadableItem
  let documentUri: URL?
  let provider: (@Sendable (ReadableItem) async throws -> URL?)?
  let key: ReaderDocumentTaskKey
  let content: (ReaderDocumentState) -> Content
  @State private var document: ReaderDocumentState
  public init(
    item: ReadableItem, documentUri: URL?,
    documentUriProvider: (@Sendable (ReadableItem) async throws -> URL?)?,
    providerID: String = "default", attempt: Int,
    @ViewBuilder content: @escaping (ReaderDocumentState) -> Content
  ) {
    self.item = item
    self.documentUri = documentUri
    provider = documentUriProvider
    self.content = content
    key = .init(
      itemID: item.id, uri: documentUri?.absoluteString, providerID: providerID, attempt: attempt)
    _document = State(initialValue: documentUri.map(ReaderDocumentState.Ready) ?? .Loading)
  }
  public var body: some View {
    content(document).task(latest: key) {
      document = documentUri.map(ReaderDocumentState.Ready) ?? .Loading
      do {
        let result = try await readerDocument(
          item: item, documentUri: documentUri, documentUriProvider: provider)
        try Task.checkCancellation()
        document = result
      } catch
      { /* readerDocument maps failures; cancellation leaves publication to the new task. */  }
    }
  }
}
