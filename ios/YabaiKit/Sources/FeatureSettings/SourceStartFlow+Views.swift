import CoreModel
import FeatureNavigation
import SwiftUI
import YabaiUI

@MainActor @Observable public final class SourceStartOwner {
  public private(set) var page: SourceType?
  public private(set) var signingIn = false
  /// The form is open over a server that is signed in and hasn't synced yet.
  private(set) var editingDetails = false
  /// The app applies a sign-in a moment after the tap. Over a saved account, only a sign-in seen running can end.
  @ObservationIgnored private var awaitsStart = false
  public let files = FilesImportState()
  let live = LiveServers()
  let initialServer: SourceType?
  public init(initialServer: SourceType? = nil) {
    self.initialServer = initialServer
    page = initialServer
  }

  /// The pages open over the first one, in order.
  enum Step: Hashable { case server, reconnect }
  var steps: [Step] {
    (initialServer == nil && page != nil ? [.server] : []) + (page != nil && editingDetails ? [.reconnect] : [])
  }
  /// Back, or the Back button's menu, closed everything after `left`.
  func keep(_ left: [Step], entry: SourceSettingsEntry?, back: () -> Void) {
    let open = steps
    if open.contains(.reconnect), !left.contains(.reconnect), let entry { closeEditor(entry) }
    if open.contains(.server), !left.contains(.server) { back() }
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
    editingDetails = false
    page = nil
  }
  func editDetails() { editingDetails = true }
  /// Ends a sign-in, and puts the saved server back over anything typed and not sent.
  func closeEditor(_ entry: SourceSettingsEntry) {
    guard editingDetails else { return }
    signingIn = false
    editingDetails = false
    entry.actions.onCancelConnect()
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
    awaitsStart = entry.connection.hasStoredSession
    entry.actions.onConnect()
  }
  func startSync(_ entry: SourceSettingsEntry, connected: (SourceType) -> Void) {
    if entry.connection.isConnecting { awaitsStart = false }
    guard !Task.isCancelled, page == entry.sourceType, signingIn, !awaitsStart, entry.connection.hasStoredSession,
      !entry.connection.isConnecting
    else { return }
    signingIn = false
    guard !entry.connection.isError else { return }
    editingDetails = false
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
  let sync: FirstSyncState?
  let retry: String?
  let form: ServerFormOwner.Presentation
  let canConnectAnother: Bool

  init(entry: SourceSettingsEntry, starting: Bool, canConnectAnother: Bool) {
    let name = entry.sourceType.displayName()
    self.canConnectAnother = canConnectAnother
    form = .init(entry.connection, firstLaunch: true)
    if entry.connection.hasStoredSession {
      title = name
      let value = firstSyncState(
        entry.connection, lastSyncedAtEpochMillis: entry.lastSyncedAtEpochMillis,
        startingSync: starting)
      sync = value
      retry = value.failed ? "Try again" : value.notStarted ? "Sync now" : nil
    } else {
      title = "Connect \(name)"
      sync = nil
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
  /// One list of open pages. A page that declares the next one with `navigationDestination(isPresented:)` while it is
  /// itself such a destination can redraw for minutes: each redraw declares it again, and declaring it redraws.
  private var steps: Binding<[SourceStartOwner.Step]> {
    Binding(get: { entry == nil ? [] : owner.steps }, set: { owner.keep($0, entry: entry, back: back) })
  }

  private struct SignInPhase: Equatable {
    let source: SourceType?
    let signingIn, stored, connecting, error: Bool
  }
  private var phase: SignInPhase {
    let connection = entry?.connection
    return SignInPhase(
      source: owner.page, signingIn: owner.signingIn, stored: connection?.hasStoredSession == true,
      connecting: connection?.isConnecting == true, error: connection?.isError == true)
  }

  public var body: some View {
    @Bindable var files = owner.files
    NavigationStack(path: steps) {
      Group {
        if direct, entry != nil {
          StartServer(owner: owner, handed: pages.servers) { connect($0, $1) }
        } else {
          SourceStartHost {
            SourceStartChoices(mode: mode, choices: owner.choices, select: select, close: onClose)
          }
        }
      }
      .modifier(StartBar(title: showsBack ? Self.title : nil, back: back))
      .appInternalBackAction(enabled: showsBack && steps.wrappedValue.isEmpty, action: back)
      .navigationDestination(for: SourceStartOwner.Step.self) { step in
        switch step {
        case .server:
          StartServer(owner: owner, handed: pages.servers) { connect($0, $1) }
            .appPageBar(title: Self.title, size: .step)
        case .reconnect:
          StartServer(owner: owner, handed: pages.servers) { reconnect($0, $1) }
            .appPageBar(title: "Reconnect", size: .step)
        }
      }
    }.feeds(owner.live, pages.servers)
      .filesImportPicker(isPresented: $files.isPresented, onPick: { onPick?($0) })
      // Every page of the flow is under this one, so a sign-in is followed whichever of them is on top.
      .task(id: phase) { if let entry { owner.startSync(entry, connected: onServerConnected) } }
      .appDynamicType()
      #if os(iOS)
        .toolbar(.hidden, for: .tabBar)
      #endif
  }

  private static let title = "Add a source"

  private func connect(_ entry: SourceSettingsEntry, _ model: ConnectPresentation) -> some View {
    SourceStartHost {
      SourceConnectPage(
        model: model, entry: entry,
        signIn: { owner.signIn(entry) }, open: { owner.openLibrary(onOpenLibrary) },
        another: owner.connectAnother, cancel: { owner.cancelSignIn(entry) }, editDetails: owner.editDetails,
        catalog: catalog, cover: cover
      ).id(entry.sourceType)
    }
  }

  private func reconnect(_ entry: SourceSettingsEntry, _ model: ConnectPresentation) -> some View {
    SourceStartHost {
      ConnectionStep(
        entry: entry, form: model.form, initiallyEditing: true, cancel: { owner.cancelSignIn(entry) },
        closeForm: { owner.closeEditor(entry) }, connect: { owner.signIn(entry) })
    }
  }
}

/// The server a pushed page is about, as it is now; see `LiveServers`.
private struct StartServer<Content: View>: View {
  let owner: SourceStartOwner
  let handed: [SourceSettingsEntry]
  @ViewBuilder let content: (SourceSettingsEntry, ConnectPresentation) -> Content
  /// Back clears the page first; what slides away keeps its content.
  @State private var last: SourceType?

  var body: some View {
    Group {
      if let entry = owner.live.entry(owner.page ?? last, handed: handed) {
        content(entry, owner.connectPage(entry, servers: owner.live.all(handed)))
      }
    }.onChange(of: owner.page, initial: true) { _, page in if let page { last = page } }
  }
}

/// The first launch opens on its own words; a page you went to shows Back and what this is.
private struct StartBar: ViewModifier {
  let title: String?
  let back: () -> Void
  func body(content: Content) -> some View {
    if let title {
      content.appPageBar(title: title, size: .step) { AppIconButton(.ArrowBack, label: "Back", action: back) }
    } else {
      content.appTopBar()
    }
  }
}

struct SourceStartChoices: View {
  let mode: SourceStartMode
  let choices: [SourceStartOwner.Choice]
  let select: (SourceType) -> Void
  let close: () -> Void
  @Environment(\.loopColors) private var colors

  var body: some View {
    SourceStartPage {
      if mode == .firstLaunch {
        HStack(spacing: AppLayout.headingGap) {
          AppIcon(.CollectionsBookmark).foregroundStyle(colors.action)
          Text("Yabai").loopText(LoopType.action).foregroundStyle(colors.onBackground)
        }
      }
      SourceStartHeadline(
        text: "Where are\nyour ", accented: "books?", accent: colors.action, style: LoopType.sourceTitle)
      SourceStartLead("Connect a library or open a file. You can add more sources later.")
    } actions: {
      VStack(spacing: .zero) {
        ForEach(choices, id: \.source) { choice in
          AppDivider()
          SourceStartChoice(choice: choice) { select(choice.source) }
        }
        AppDivider()
      }
      if let notNow = SourceStartOwner.notNow(mode, close: close) {
        LoopSecondaryAction("Not now", action: notNow)
      }
    }
  }
}

private struct SourceStartChoice: View {
  let choice: SourceStartOwner.Choice
  let action: () -> Void
  @Environment(\.loopColors) private var colors

  var body: some View {
    AppCoverButton(choice.buttonLabel, action: action) {
      HStack(spacing: AppLayout.gridGap) {
        SourceMark(choice.source)
        VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
          Text(choice.title).loopText(LoopType.action).foregroundStyle(colors.onBackground)
            .frame(maxWidth: .infinity, alignment: .leading)
          Text(choice.supporting).loopText(LoopType.sourceDescription).foregroundStyle(colors.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        AppIcon(.ArrowForward).foregroundStyle(colors.muted)
      }.padding(.vertical, AppLayout.gridGap).frame(minHeight: LoopSettingsLayout.choiceMinHeight)
    }
  }
}

/// A server's connect page. Before signing in: the form. Once signed in from here, it starts the first sync and shows
/// it filling, with Open library ready at once, since books appear as they arrive.
struct SourceConnectPage: View {
  let model: ConnectPresentation
  let entry: SourceSettingsEntry
  let signIn: () -> Void
  let open: () -> Void
  let another: () -> Void
  var cancel: () -> Void = {}
  var editDetails: () -> Void = {}
  var catalog: [ReadableItem] = []
  var cover: (@MainActor (ReadableItem) -> AnyView)? = nil

  var body: some View {
    if let sync = model.sync {
      SourceStartPage {
        SourceHeading(source: entry.sourceType, status: sync.title)
        if sync.failed {
          ServerProblemText(
            problem: serverProblem(
              entry.sourceType, sync.detail ?? "", signedIn: true, unreachable: entry.connection.unreachable,
              next: "You're signed in, so you can sync as soon as it answers."),
            lead: true)
        } else if sync.running {
          SourceStartLead("Books appear as they arrive, so you can start reading now.")
        } else if let detail = sync.detail {
          SourceStartLead(detail)
        }
      } actions: {
        firstSync(sync)
      }
    } else {
      ConnectionStep(entry: entry, form: model.form, cancel: cancel, connect: signIn)
    }
  }

  @ViewBuilder private func firstSync(_ sync: FirstSyncState) -> some View {
    if !sync.failed && !sync.notStarted {
      SyncedBooks(source: entry.sourceType, catalog: catalog, cover: cover)
    }
    if sync.running {
      SyncBar(fraction: entry.connection.syncProgressFraction)
      SettingsPageLine(sync.detail ?? "Syncing").padding(.bottom, AppLayout.gridGap)
    }
    if let retry = model.retry {
      LoopPrimaryAction(retry, icon: .Refresh, action: entry.actions.onSync)
      LoopSecondaryAction("Edit details", action: editDetails)
      LoopSecondaryAction("Open library", action: open)
    } else {
      LoopPrimaryAction("Open library", icon: entry.sourceType.navigationIcon(), action: open)
    }
    if model.canConnectAnother { LoopSecondaryAction("Connect another", action: another) }
  }
}

private struct SyncedBooks: View {
  let source: SourceType
  let catalog: [ReadableItem]
  let cover: (@MainActor (ReadableItem) -> AnyView)?
  @Environment(\.loopColors) private var colors
  private static let turn = 7.0

  var body: some View {
    let books = SourceBookPreview(source: source, items: catalog)
    if books.count > 0 {
      VStack(spacing: AppLayout.gridGap) {
        if let cover {
          let jackets = Array(books.sample.prefix(3))
          HStack(spacing: -AppLayout.headingGap) {
            ForEach(Array(jackets.enumerated()), id: \.element.id) { index, item in
              SettingsJacket(item: item, cover: cover)
                .frame(maxWidth: LoopSettingsLayout.statementCoverWidth)
                .rotationEffect(.degrees((Double(index) - Double(jackets.count - 1) / 2) * Self.turn))
            }
          }.accessibilityHidden(true)
        }
        Text(books.label).loopText(LoopType.action).foregroundStyle(colors.onBackground)
      }.frame(maxWidth: .infinity).padding(.bottom, AppLayout.gridGap)
    }
  }
}
