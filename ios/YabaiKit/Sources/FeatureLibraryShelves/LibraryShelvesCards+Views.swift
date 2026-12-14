import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// Phone rows use the system's book-row cover, 20 side inset and 14 cover-to-text gap.
public struct ShelfListRow: View {
  let item: ReadableItem
  let title: String
  let supporting: String
  let trailing: String
  let provider: LibraryCoverURLProvider
  let visible: LibraryCoverVisibleAction
  let loading: Bool
  let notify: Bool
  let progress: Float?
  let downloaded: Bool
  let read: Bool
  let menu: [AppContextAction]
  let action: () -> Void
  public init(item: ReadableItem, title: String, supportingText: String, trailingText: String,
              coverImageUrlProvider: @escaping LibraryCoverURLProvider, onCoverVisible: @escaping LibraryCoverVisibleAction,
              coverLoadingEnabled: Bool = true, progressFraction: Float? = nil, isDownloaded: Bool = false, isRead: Bool = false,
              notifyCoverVisibleOnCompose: Bool = true, contextActions: [AppContextAction] = [], onClick: @escaping () -> Void) {
    self.item = item; self.title = title; supporting = supportingText; trailing = trailingText
    provider = coverImageUrlProvider; visible = onCoverVisible; loading = coverLoadingEnabled
    notify = notifyCoverVisibleOnCompose; progress = progressFraction; downloaded = isDownloaded; read = isRead
    menu = contextActions; action = onClick
  }
  public var body: some View {
    AppBookRow(title, onClick: action) {
      ShelfCover(item: item, coverImageUrlProvider: provider, onCoverVisible: visible,
        coverLoadingEnabled: loading, notifyVisibleOnCompose: notify, isDownloaded: downloaded, isRead: read)
        .overlay(alignment: .bottom) { if let progress { LibraryCoverProgressBar(fraction: progress) } }
    } supporting: {
      AppBookRowLine(supporting)
      AppBookRowLine(trailing)
    }.padding(.horizontal, AppLayout.inset)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(title)
      .accessibilityValue([supporting, trailing, read ? "Read" : "", downloaded ? "Downloaded" : ""]
        .filter { !$0.isEmpty }.joined(separator: ", "))
      .accessibilityAddTraits(.isButton)
      .accessibilityAction { action() }
      .appContextMenu(menu)
  }
}
