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
    init(_ source: SourceType, pending: Bool = false) {
      self.source = source
      title = source == .LOCAL ? "Files on this device" : source.displayName()
      supporting = pending ? "Finish first sync" : source.startChoiceLine()
    }
  }
  static func choices(_ servers: [SourceSettingsEntry], mode: SourceStartMode = .firstLaunch) -> [Choice] {
    servers.map { ChoiceKey($0, mode: mode) }.compactMap(\.choice) + [Choice(.LOCAL)]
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
  func cancelSignIn(_ entry: SourceSettingsEntry) {
    guard signingIn, page == entry.sourceType else { return }
    signingIn = false
    entry.actions.onCancelConnect()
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
    guard !entry.connection.isError else { return }
    connected(entry.sourceType)
    entry.actions.onSync()
  }

  private struct ChoiceKey: Equatable {
    let source: SourceType
    let stored: Bool
    let pending: Bool

    init(_ entry: SourceSettingsEntry, mode: SourceStartMode) {
      source = entry.sourceType
      stored = entry.connection.hasStoredSession
      pending = mode == .addSource
        && entry.connection.needsFirstSync(lastSyncedAt: entry.lastSyncedAtEpochMillis)
    }

    var choice: Choice? { stored && !pending ? nil : Choice(source, pending: pending) }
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

  func receive(_ servers: [SourceSettingsEntry], mode: SourceStartMode = .firstLaunch) {
    let key = servers.map { ChoiceKey($0, mode: mode) }
    if key != choiceKey {
      choiceKey = key
      choices = key.compactMap(\.choice) + [Choice(.LOCAL)]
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
  let mode: SourceStartMode
  @State var owner: SourceStartOwner
  func update() { owner.receive(servers, mode: mode) }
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
      syncNote = value.running ? "You can leave this page while your library syncs." : nil
      retry = value.failed ? "Try again" : value.notStarted ? "Sync now" : nil
    } else {
      title = "Connect \(name)"
      lead = "Sign in with the account you use on your server."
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
  private let catalog: [ReadableItem]
  private let cover: (@MainActor (ReadableItem) -> AnyView)?
  private var pages: StartPages
  private var owner: SourceStartOwner { pages.owner }

  /// onImportFile runs at the tap. Pass onPick when this flow stays mounted to present
  /// Files. A route that closes on tap must host the picker above the flow instead.
  public init(
    mode: SourceStartMode, servers: [SourceSettingsEntry],
    onImportFile: @escaping () -> Void, onServerConnected: @escaping (SourceType) -> Void,
    onOpenLibrary: @escaping (SourceType) -> Void, onClose: @escaping () -> Void,
    initialServer: SourceType? = nil, owner: SourceStartOwner? = nil,
    catalog: [ReadableItem] = [], cover: (@MainActor (ReadableItem) -> AnyView)? = nil,
    onPick: (@MainActor (URL) -> Void)? = nil
  ) {
    self.catalog = catalog
    self.cover = cover
    self.onPick = onPick
    self.mode = mode
    self.onImportFile = onImportFile
    self.onServerConnected = onServerConnected
    self.onOpenLibrary = onOpenLibrary
    self.onClose = onClose
    pages = StartPages(
      servers: servers, mode: mode, owner: owner ?? SourceStartOwner(initialServer: initialServer))
  }

  private var entry: SourceSettingsEntry? { pages.servers.first { $0.sourceType == owner.page } }
  private var direct: Bool { owner.initialServer != nil }
  private var showsBack: Bool { owner.showsBack(mode) }
  private func back() {
    if let entry { owner.cancelSignIn(entry) }
    owner.back(close: onClose)
  }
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
      .appTopBar(title: showsBack ? "Add a source" : nil, leading: {
        if showsBack { AppIconButton(.ArrowBack, label: "Back", action: back) }
      })
      .appInternalBackAction(enabled: showsBack && !pushed.wrappedValue, action: back)
      .navigationDestination(isPresented: pushed) {
        AppScreenHost {
          if let entry, let model = owner.model { connect(entry, model) }
        }.appTopBar(title: "Add a source")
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
      another: owner.connectAnother, cancel: { owner.cancelSignIn(entry) },
      catalog: catalog, cover: cover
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
  @Environment(\.loopColors) private var colors
  @ScaledMetric private var scale: CGFloat = 1

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      HStack(spacing: AppLayout.headingGap) {
        AppIcon(.CollectionsBookmark).foregroundStyle(colors.action)
        Text(mode == .firstLaunch ? "Yabai" : "Add a source").loopText(LoopType.action)
      }
      let books = Text("books?").font(LoopType.scaled(LoopType.wideTitle, by: scale).font)
        .italic().foregroundColor(colors.action)
      Text("Where are\nyour \(books)")
        .loopText(LoopType.sourceTitle, naturalHeight: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
      Text("Connect a library or open a file. You can add more sources later.")
        .loopText(LoopType.synopsis).foregroundStyle(colors.muted)
      VStack(spacing: .zero) {
        ForEach(choices, id: \.source) { choice in
          divider
          sourceRow(choice)
        }
        divider
      }
      if let notNow = SourceStartOwner.notNow(mode, close: close) {
        AppTextButton("Not now", action: notNow).frame(maxWidth: .infinity)
      }
    }
    .foregroundStyle(colors.onBackground)
    .frame(maxWidth: 560, alignment: .leading)
    .frame(maxWidth: .infinity)
    .padding(.top, AppLayout.sectionGap)
  }

  private var divider: some View {
    Rectangle().fill(colors.hair).frame(height: AppLayout.hairline).accessibilityHidden(true)
  }

  private func sourceRow(_ choice: SourceStartOwner.Choice) -> some View {
    let icon = choice.source.navigationIcon()
    let mark = icon == .Folder ? colors.positive : icon == .CollectionsBookmark ? colors.highlight : colors.action
    return AppCoverButton(choice.buttonLabel, action: { select(choice.source) }) {
      HStack(spacing: AppLayout.gridGap) {
        SourceBadge(icon: icon, mark: mark)
        VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
          Text(choice.title).loopText(LoopType.action).foregroundStyle(colors.onBackground)
            .frame(maxWidth: .infinity, alignment: .leading)
          Text(choice.supporting).loopText(LoopType.sourceDescription)
            .foregroundStyle(colors.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
        }.frame(maxWidth: .infinity, alignment: .leading)
        AppIcon(.ArrowForward).foregroundStyle(colors.muted)
      }.padding(.vertical, AppLayout.gridGap).frame(minHeight: 88)
    }
  }
}

private struct SourceBadge: View {
  let icon: AppIcons
  let mark: Color
  @Environment(\.loopColors) private var colors

  var body: some View {
    AppIcon(icon).foregroundStyle(mark)
      .frame(width: AppLayout.iconTouchSize, height: AppLayout.iconTouchSize)
      .background(mark.opacity(colors.highContrast ? 0 : 0.13),
                  in: RoundedRectangle(cornerRadius: AppLayout.gridGap))
      .accessibilityHidden(true)
  }
}

struct SourceConnectPage: View {
  let model: ConnectPresentation
  let entry: SourceSettingsEntry
  let signIn: () -> Void
  let open: () -> Void
  let another: () -> Void
  var cancel: () -> Void = {}
  var catalog: [ReadableItem] = []
  var cover: (@MainActor (ReadableItem) -> AnyView)? = nil
  @Environment(\.loopColors) private var colors
  @ScaledMetric private var scale: CGFloat = 1

  @State private var editing = false
  @State private var editingPending = false

  private var displayedSync: FirstSyncState? { editingPending ? nil : model.sync }
  private var connecting: Bool { displayedSync == nil && model.form.connecting }
  private var failed: Bool { displayedSync == nil && !connecting && entry.connection.isError && !editing }

  private func submit() {
    editing = false
    signIn()
  }

  private var heading: some View {
    let source = entry.sourceType
    let icon = source.navigationIcon()
    let mark = icon == .CollectionsBookmark ? colors.highlight : colors.action
    return VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      HStack(spacing: AppLayout.headingGap) {
        SourceBadge(icon: icon, mark: mark)
        Text(source.displayName()).loopText(LoopType.action)
      }
      let name = Text(source.displayName()).font(LoopType.scaled(LoopType.title, by: scale).font)
        .italic().foregroundColor(mark)
      Group {
        if let sync = displayedSync {
          Text(sync.title)
        } else if connecting || failed {
          Text(connecting ? "Connecting" : "Can’t connect")
        } else {
          Text("Connect to\n\(name)")
        }
      }.loopText(LoopType.connectionTitle, naturalHeight: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
      let detail: String? = if failed {
        "Check your server address and credentials, then try again."
      } else if displayedSync?.failed == true {
        "You’re signed in. Check your connection and try syncing again."
      } else {
        connecting ? entry.connection.message : displayedSync?.detail ?? model.lead
      }
      if let detail {
        Text(detail).loopText(LoopType.synopsis).foregroundStyle(colors.muted)
      }
    }.foregroundStyle(colors.onBackground)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      heading.padding(.top, displayedSync != nil || connecting || failed ? AppLayout.sectionGap : .zero)
      if connecting {
        SyncBar(fraction: nil)
        AppTextButton("Cancel", action: cancel).frame(maxWidth: .infinity)
      } else if failed {
        LoopPrimaryAction("Try again", icon: .Refresh, enabled: model.form.state.canConnect, action: submit)
        AppTextButton("Edit details") { editing = true }.frame(maxWidth: .infinity)
      } else if let sync = displayedSync {
        if !sync.failed && !sync.notStarted {
          SyncedBooks(source: entry.sourceType, catalog: catalog, cover: cover)
        }
        if sync.running {
          SyncBar(fraction: entry.connection.syncProgressFraction)
          if let note = model.syncNote { SettingsPageLine(note) }
        }
        if let retry = model.retry {
          LoopPrimaryAction(retry, icon: .Refresh, action: entry.actions.onSync)
          if sync.notStarted {
            AppTextButton("Edit details") {
              editing = true
              editingPending = true
            }.frame(maxWidth: .infinity)
          }
          AppTextButton("Open library", action: open).frame(maxWidth: .infinity)
        } else {
          LoopPrimaryAction("Open library", icon: entry.sourceType.navigationIcon(), action: open)
        }
        if model.canConnectAnother { AppTextButton("Connect another", action: another).frame(maxWidth: .infinity) }
      } else {
        VStack(spacing: AppLayout.sheetLabelTop) {
          ServerConnectionForm(model: model.form, actions: entry.actions, connect: submit, cancel: cancel)
          SettingsPageLine(
            "If the first address doesn’t respond, Yabai tries the backup URL.",
            style: DesignTokens.Typography.bodySmall
          ).padding(.horizontal, AppLayout.smallGap)
        }
      }
      if editingPending && !connecting {
        AppTextButton("Cancel") {
          editingPending = false
          editing = false
        }.frame(maxWidth: .infinity)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
      .onChange(of: entry.connection.activeAction) { _, action in
        if action == .sync { editingPending = false }
      }
  }
}

private struct SyncedBooks: View {
  let source: SourceType
  let catalog: [ReadableItem]
  let cover: (@MainActor (ReadableItem) -> AnyView)?
  @Environment(\.loopColors) private var colors

  var body: some View {
    let books = SourceBookPreview(source: source, items: catalog)
    if books.count > 0 {
      VStack(spacing: AppLayout.gridGap) {
        if let cover {
          let jackets = Array(books.sample.prefix(3))
          HStack(spacing: -AppLayout.headingGap) {
            ForEach(Array(jackets.enumerated()), id: \.element.id) { index, item in
              Rectangle().fill(.clear).aspectRatio(2.0 / 3.0, contentMode: .fit)
                .overlay { cover(item) }
                .frame(maxWidth: LoopReadingLayout.smallWidth)
                .rotationEffect(.degrees((Double(index) - Double(jackets.count - 1) / 2) * 7))
            }
          }.accessibilityHidden(true)
        }
        Text(books.label).loopText(LoopType.action).foregroundStyle(colors.onBackground)
      }.frame(maxWidth: .infinity)
    }
  }
}
