import CoreModel
import FeatureNavigation
import SwiftUI
import YabaiUI

@MainActor @Observable public final class SourceStartOwner {
  public private(set) var page: SourceType?
  public private(set) var signingIn = false
  public let files = FilesImportState()
  let initialServer: SourceType?
  public init(initialServer: SourceType? = nil) {
    self.initialServer = initialServer
    page = initialServer
  }

  struct Choice {
    let source: SourceType
    let title: String
    let supporting: String
    var buttonLabel: String { "\(title), \(supporting)" }
    init(_ source: SourceType) {
      self.source = source
      title = source == .LOCAL ? "Files on this device" : source.displayName()
      supporting = source.startChoiceLine()
    }
  }
  static func choices(_ servers: [SourceSettingsEntry]) -> [Choice] {
    servers.filter { !$0.connection.hasStoredSession }.map { Choice($0.sourceType) } + [
      Choice(.LOCAL)
    ]
  }
  func select(_ source: SourceType, servers: [SourceSettingsEntry], importFile: () -> Void, presentPicker: Bool) {
    if source == .LOCAL {
      importFile()
      if presentPicker { files.present() }
    } else if let entry = servers.first(where: { $0.sourceType == source }) {
      // The push can read the destination before StartPages.update runs again.
      _ = connectPage(entry, servers: servers)
      page = source
    }
  }
  static func notNow(_ mode: SourceStartMode, close: @escaping () -> Void) -> (() -> Void)? {
    mode == .firstLaunch ? close : nil
  }
  func showsBack(_ mode: SourceStartMode) -> Bool {
    mode == .addSource || (initialServer != nil && page != nil)
  }
  func openLibrary(_ open: (SourceType) -> Void) {
    if let page { open(page) }
  }
  func connectAnother() {
    signingIn = false
    page = nil
  }
  func back(close: () -> Void) {
    if initialServer == nil && page != nil { connectAnother() } else { close() }
  }
  func signIn(_ entry: SourceSettingsEntry) {
    guard entry.connection.canSubmit else { return }
    signingIn = true
    entry.actions.onConnect()
  }
  func startSync(_ entry: SourceSettingsEntry, connected: (SourceType) -> Void) {
    guard !Task.isCancelled, page == entry.sourceType, signingIn, entry.connection.hasStoredSession,
      !entry.connection.isConnecting
    else { return }
    signingIn = false
    connected(entry.sourceType)
    entry.actions.onSync()
  }

  private struct ChoiceKey: Equatable {
    let source: SourceType
    let stored: Bool
  }
  private struct ConnectKey: Equatable {
    let source: SourceType
    let connection: RemoteSourceConnectionUiState
    let connectivity: SourceConnectivityState
    let lastSync: Int64?
    let starting: Bool
    let another: Bool
  }

  @ObservationIgnored private var choiceKey: [ChoiceKey]?
  @ObservationIgnored private(set) var choices: [Choice] = []
  @ObservationIgnored private var connectKey: ConnectKey?
  @ObservationIgnored private(set) var model: ConnectPresentation?

  func receive(_ servers: [SourceSettingsEntry]) {
    let key = servers.map {
      ChoiceKey(source: $0.sourceType, stored: $0.connection.hasStoredSession)
    }
    if key != choiceKey {
      choiceKey = key
      choices = Self.choices(servers)
    }
    if let entry = servers.first(where: { $0.sourceType == page }) {
      _ = connectPage(entry, servers: servers)
    } else {
      connectKey = nil
      model = nil
    }
  }

  func connectPage(_ entry: SourceSettingsEntry, servers: [SourceSettingsEntry])
    -> ConnectPresentation
  {
    let key = ConnectKey(
      source: entry.sourceType, connection: entry.connection, connectivity: entry.connectivity,
      lastSync: entry.lastSyncedAtEpochMillis, starting: signingIn,
      another: servers.contains {
        !$0.connection.hasStoredSession && $0.sourceType != entry.sourceType
      })
    if key == connectKey, let model { return model }
    let next = ConnectPresentation(
      entry: entry, starting: signingIn, canConnectAnother: key.another)
    connectKey = key
    model = next
    return next
  }
}

// SwiftUI refreshes this property before evaluating the navigation and page builders.
@MainActor private struct StartPages: @MainActor DynamicProperty {
  let servers: [SourceSettingsEntry]
  @State var owner: SourceStartOwner
  func update() { owner.receive(servers) }
}

struct ConnectPresentation {
  let title: String
  let lead: String?
  let sync: FirstSyncState?
  let syncNote: String?
  let retry: String?
  let form: ServerFormOwner.Presentation
  let canConnectAnother: Bool
  let server: ServerStatusPresentation

  init(entry: SourceSettingsEntry, starting: Bool, canConnectAnother: Bool) {
    let name = entry.sourceType.displayName()
    self.canConnectAnother = canConnectAnother
    form = .init(entry.connection, firstLaunch: true)
    server = ServerStatusPresentation(entry)
    if entry.connection.hasStoredSession {
      title = name
      lead = nil
      let value = firstSyncState(
        entry.connection, lastSyncedAtEpochMillis: entry.lastSyncedAtEpochMillis,
        startingSync: starting)
      sync = value
      syncNote =
        (value.running
          ? "Your books appear when it's done, and you can leave this page meanwhile. " : "")
        + "\(name) opens first when you start the app."
      retry = value.failed ? "Try again" : value.notStarted ? "Sync now" : nil
    } else {
      title = "Connect \(name)"
      lead = "Use the address you open \(name) at in a browser, and your \(name) account."
      sync = nil
      syncNote = nil
      retry = nil
    }
  }
}

/// Present outside the tab bar. An initial server is the root, so Back closes this flow.
public struct SourceStartFlow: View {
  private let mode: SourceStartMode
  private let onImportFile: () -> Void
  private let onPick: (@MainActor (URL) -> Void)?
  private let onServerConnected: (SourceType) -> Void
  private let onOpenLibrary: (SourceType) -> Void
  private let onClose: () -> Void
  private var pages: StartPages
  private var owner: SourceStartOwner { pages.owner }

  /// onImportFile runs at the tap. Pass onPick when this flow stays mounted to present
  /// Files. A route that closes on tap must host the picker above the flow instead.
  public init(
    mode: SourceStartMode, servers: [SourceSettingsEntry],
    onImportFile: @escaping () -> Void, onServerConnected: @escaping (SourceType) -> Void,
    onOpenLibrary: @escaping (SourceType) -> Void, onClose: @escaping () -> Void,
    initialServer: SourceType? = nil, owner: SourceStartOwner? = nil,
    onPick: (@MainActor (URL) -> Void)? = nil
  ) {
    self.onPick = onPick
    self.mode = mode
    self.onImportFile = onImportFile
    self.onServerConnected = onServerConnected
    self.onOpenLibrary = onOpenLibrary
    self.onClose = onClose
    pages = StartPages(
      servers: servers, owner: owner ?? SourceStartOwner(initialServer: initialServer))
  }

  private var entry: SourceSettingsEntry? { pages.servers.first { $0.sourceType == owner.page } }
  private var direct: Bool { owner.initialServer != nil }
  private var showsBack: Bool { owner.showsBack(mode) }
  private func back() { owner.back(close: onClose) }
  private func select(_ source: SourceType) {
    owner.select(source, servers: pages.servers, importFile: onImportFile, presentPicker: onPick != nil)
  }
  private var pushed: Binding<Bool> {
    Binding(get: { !direct && entry != nil }, set: { if !$0 && owner.page != nil { back() } })
  }

  public var body: some View {
    @Bindable var files = owner.files
    NavigationStack {
      AppScreenHost {
        if direct, let entry, let model = owner.model {
          connect(entry, model)
        } else {
          SourceStartChoices(
            mode: mode, choices: owner.choices,
            select: select, close: onClose)
        }
      }
      .appTopBar(leading: {
        if showsBack { AppIconButton(.ArrowBack, label: "Back", action: back) }
      })
      .appInternalBackAction(enabled: showsBack && !pushed.wrappedValue, action: back)
      .navigationDestination(isPresented: pushed) {
        AppScreenHost {
          if let entry, let model = owner.model { connect(entry, model) }
        }.appTopBar()
      }
    }.filesImportPicker(isPresented: $files.isPresented, onPick: { onPick?($0) })
      .appDynamicType()
      #if os(iOS)
        .toolbar(.hidden, for: .tabBar)
      #endif
  }

  private func connect(_ entry: SourceSettingsEntry, _ model: ConnectPresentation) -> some View {
    SourceConnectPage(
      model: model, entry: entry,
      signIn: { owner.signIn(entry) }, open: { owner.openLibrary(onOpenLibrary) },
      another: owner.connectAnother
    )
    .id(entry.sourceType)
    .task(id: [owner.signingIn, entry.connection.hasStoredSession, entry.connection.isConnecting]) {
      owner.startSync(entry, connected: onServerConnected)
    }
  }
}

struct SourceStartChoices: View {
  let mode: SourceStartMode
  let choices: [SourceStartOwner.Choice]
  let select: (SourceType) -> Void
  let close: () -> Void
  @Environment(\.appTheme) private var theme
  private static let gap: CGFloat = 30

  var body: some View {
    VStack(alignment: .leading, spacing: Self.gap) {
      ThemeCovers(theme: theme, size: .launch).padding(.leading, AppLayout.smallGap)
      SourceStartHeading(
        title: "Where are your books?",
        lead:
          "yabai reads EPUB, PDF and comics (CBZ and CBR) from your own server or from this device."
      )
      VStack(spacing: AppLayout.inset) {
        AppSettingsGroup {
          ForEach(Array(choices.enumerated()), id: \.element.source) { index, choice in
            if index > 0 {
              AppSettingsRowDivider(
                inset: AppLayout.controlInset + AppLayout.menuItemHeight + AppLayout.gridGap)
            }
            AppSettingsRow(
              choice.title, supporting: choice.supporting, onClick: { select(choice.source) },
              buttonLabel: choice.buttonLabel, leading: {
                AppIcon(choice.source.navigationIcon()).foregroundStyle(
                  theme.colors.onSurfaceVariant.color
                )
                .frame(width: AppLayout.menuItemHeight, height: AppLayout.menuItemHeight)
                .background(theme.colors.surfaceContainerHighest.color, in: Circle())
              })
          }
        }
        if let notNow = SourceStartOwner.notNow(mode, close: close) {
          VStack(spacing: AppLayout.tinyGap) {
            AppTextButton("Not now", action: notNow)
            SettingsPageLine(
              "You can connect more servers later in Settings.",
              style: DesignTokens.Typography.bodySmall
            )
            .multilineTextAlignment(.center)
          }
        }
      }
    }
  }
}

struct SourceConnectPage: View {
  let model: ConnectPresentation
  let entry: SourceSettingsEntry
  let signIn: () -> Void
  let open: () -> Void
  let another: () -> Void
  @Environment(\.dynamicTypeSize) private var textSize
  private static let actionHeight: CGFloat = 46

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      VStack(alignment: .leading, spacing: AppLayout.controlInset) {
        SourceStartHeading(title: model.title, lead: model.lead)
        if model.sync != nil { ServerStatus(model: model.server) }
      }
      if let sync = model.sync {
        AppPanel {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            Text(sync.title).appTextStyle(AppMaterialTypography.titleMedium).accessibilityAddTraits(.isHeader)
            if sync.running {
              SyncBar(fraction: entry.connection.syncProgressFraction).padding(
                .top, AppLayout.countGap)
            }
            if let detail = sync.detail {
              SettingsPageLine(
                detail, error: sync.failed || sync.warning, style: DesignTokens.Typography.bodySmall
              )
            }
            if let note = model.syncNote {
              SettingsPageLine(note).padding(.top, AppLayout.headingGap)
            }
            if let retry = model.retry {
              AppTonalButton(retry, action: entry.actions.onSync).padding(.top, AppLayout.smallGap)
            }
          }.frame(maxWidth: .infinity, alignment: .leading).padding(AppLayout.inset)
        }
        let layout = textSize > .large
          ? AnyLayout(VStackLayout(spacing: AppLayout.actionGap))
          : AnyLayout(HStackLayout(spacing: AppLayout.actionGap))
        layout {
          AppButton(
            "Open library", height: Self.actionHeight, horizontalPadding: AppLayout.controlInset,
            action: open
          ).environment(\.appButtonFullWidth, true)
          if model.canConnectAnother {
            AppButton(
              "Connect another", kind: .tonal, height: Self.actionHeight,
              horizontalPadding: AppLayout.controlInset, action: another)
          }
        }
      } else {
        VStack(spacing: AppLayout.sheetLabelTop) {
          AppPanel {
            ServerConnectionForm(model: model.form, actions: entry.actions, connect: signIn)
          }
          SettingsPageLine(
            "The backup address is tried when the first one doesn't answer, such as a VPN address for when you are away from home.",
            style: DesignTokens.Typography.bodySmall
          ).padding(.horizontal, AppLayout.smallGap)
        }
      }
    }
  }
}
