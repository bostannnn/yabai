import CoreModel
import Observation
import SwiftUI
import YabaiUI

public let OnThisDeviceLine = "Books from every source, in your order."
private let KeepItTileGap: CGFloat = 4
private let KeepItTileInset: CGFloat = 24

public struct NewListServer: Hashable, Sendable, ModelCopying {
  public var sourceType: SourceType
  public var description: String
  public var name: String { sourceType.displayName() }
  public init(sourceType: SourceType, description: String) {
    self.sourceType = sourceType
    self.description = description
  }
  public static func shelf(_ sourceType: SourceType) -> Self {
    let name = sourceType.displayName()
    return Self(
      sourceType: sourceType, description: "A shelf, also in \(name)'s web app. \(name) books only."
    )
  }
  public static func readingList(_ sourceType: SourceType) -> Self {
    let name = sourceType.displayName()
    return Self(
      sourceType: sourceType,
      description: "A reading list, also in \(name)'s web reader. \(name) issues only.")
  }
  public static func == (a: Self, b: Self) -> Bool {
    a.sourceType == b.sourceType && textEquals(a.description, b.description)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(sourceType)
    hasher.combine(textKey(description))
  }
}

@MainActor @Observable public final class NewListDialogState {
  public struct Snapshot: Codable, Sendable {
    public var name: String
    public var chosen: String?
  }
  public var name: String
  public var chosen: String?
  public private(set) var focusName = false
  public private(set) var servers: [NewListServer]
  public init(servers: [NewListServer] = [], saved: Snapshot? = nil) {
    self.servers = servers
    name = saved?.name ?? ""
    chosen = saved?.chosen
  }
  public var server: NewListServer? { servers.first { textEquals($0.name, chosen ?? "") } }
  public var canCreate: Bool { !trimmed(name).isEmpty }
  public func update(servers: [NewListServer]) { self.servers = servers }
  public func appear() { focusName = true }
  public func save() -> Snapshot { Snapshot(name: name, chosen: chosen) }
  public func create(_ onCreate: (String, NewListServer?) -> Void) {
    guard canCreate else { return }
    onCreate(trimmed(name), server)
  }
}

public struct NewListDialog: View {
  @Bindable private var state: NewListDialogState
  private let title: String, onDeviceLine: String
  private let subtitle: String?
  private let onCreate: (String, NewListServer?) -> Void, onDismiss: () -> Void
  public init(
    state: NewListDialogState, subtitle: String? = nil, title: String = "New list",
    onDeviceLine: String = OnThisDeviceLine,
    onCreate: @escaping (String, NewListServer?) -> Void, onDismiss: @escaping () -> Void
  ) {
    self.state = state
    self.subtitle = subtitle
    self.title = title
    self.onDeviceLine = onDeviceLine
    self.onCreate = onCreate
    self.onDismiss = onDismiss
  }
  public var body: some View {
    AppDialogCard(title, subtitle: subtitle ?? (state.servers.isEmpty ? onDeviceLine : nil)) {
      VStack(spacing: AppLayout.gridGap) {
        AppTextField("Name", value: $state.name, focusRequest: state.focusName, singleLine: true)
        if !state.servers.isEmpty {
          VStack(spacing: KeepItTileGap) {
            AppSheetLabel("Keep it", horizontalInset: .zero)
            KeepItRow(title: "On this device", line: onDeviceLine, selected: state.server == nil) {
              state.chosen = nil
            }
            ForEach(state.servers, id: \.sourceType) { option in
              KeepItRow(
                title: "On \(option.name)", line: option.description,
                selected: state.server == option
              ) { state.chosen = option.name }
            }
          }
        }
      }
    } actions: {
      AppDialogDismissButton("Cancel", onClick: onDismiss)
      AppDialogConfirmButton("Create", enabled: state.canCreate) { state.create(onCreate) }
    }.task { state.appear() }
  }
}

struct KeepItRow: View {
  let title: String, line: String
  let selected: Bool
  let onClick: () -> Void
  var body: some View {
    AppSettingsRow(
      title, supporting: line, onClick: onClick, selected: selected,
      showChevron: false, horizontalInset: KeepItTileInset,
      leading: { AppRoundCheck(checked: selected) }
    )
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl))
  }
}
