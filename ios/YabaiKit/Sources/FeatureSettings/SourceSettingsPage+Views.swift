import CoreModel
import FeatureNavigation
import FeatureReaderPreferences
import SwiftUI
import YabaiUI

struct ServerStatusPresentation {
  let status: SourceHubStatus
  let signedInLine: String
  let error: String?
  let source: SourceType
  let unreachable: Bool?

  init(_ entry: SourceSettingsEntry) {
    let connection = entry.connection
    unreachable = connection.unreachable
    source = entry.sourceType
    status = serverConnectionStatus(entry.connectivity)
    signedInLine = [
      nonblank(settingsHostLabel(connection.baseUrl)),
      nonblank(connection.username).map { "signed in as \($0)" },
    ].compactMap { $0 }.joined(separator: " · ")
    error = connection.hasStoredSession && connection.isError ? connection.message : nil
  }
}

@MainActor struct ServerPresentation {
  let status: SourceHubStatus
  let account: String?
  let address: String
  let error: String?
  let form: ServerFormOwner.Presentation
  let library: SourceLibraryPresentation?
  let defaults: [ReadingDefaultsRow]

  init(_ entry: SourceSettingsEntry, owner: ServerPageOwner = ServerPageOwner()) {
    let connection = entry.connection
    let host = nonblank(settingsHostLabel(connection.baseUrl))
    status = serverConnectionStatus(entry.connectivity)
    account = serverAccountLine(connection)
    address = host ?? entry.sourceType.displayName()
    error = connection.hasStoredSession && connection.isError ? connection.message : nil
    form = .init(connection)
    library = connection.hasStoredSession ? SourceLibraryPresentation(entry) : nil
    defaults = connection.hasStoredSession ? owner.rows(for: entry) : []
  }
}

@MainActor @Observable final class ServerPageOwner {
  private(set) var editing = false
  @ObservationIgnored private var directions: [ReadingDirectionLibraryUiState] = []
  @ObservationIgnored private var modes: [ReaderModeLibraryUiState] = []
  @ObservationIgnored private var defaults: [ReadingDefaultsRow] = []

  func rows(for entry: SourceSettingsEntry) -> [ReadingDefaultsRow] {
    if directions != entry.readingDirectionLibraries || modes != entry.readerModeLibraries {
      directions = entry.readingDirectionLibraries
      modes = entry.readerModeLibraries
      defaults = buildReadingDefaultsRows(directionLibraries: directions, modeLibraries: modes)
    }
    return defaults
  }

  func toggleEditing() { editing.toggle() }
  func endEditing() { editing = false }
}

@MainActor private struct ServerPageInput: @MainActor DynamicProperty {
  let entry: SourceSettingsEntry
  @State var owner = ServerPageOwner()
  private(set) var model: ServerPresentation?

  mutating func update() {
    // Bind current actions even if both library lists are unchanged.
    model = ServerPresentation(entry, owner: owner)
  }
}

struct SourceSettingsPage: View {
  private var page: ServerPageInput
  private var owner: ServerPageOwner { page.owner }
  private var entry: SourceSettingsEntry { page.entry }
  private let catalog: [ReadableItem]
  private let cover: (@MainActor (ReadableItem) -> AnyView)?
  private let onDirection: (String, ComicReadingDirection) -> Void
  private let onMode: (String, ComicReaderMode) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(
    entry: SourceSettingsEntry, catalog: [ReadableItem] = [],
    cover: (@MainActor (ReadableItem) -> AnyView)? = nil, onDirection: @escaping (String, ComicReadingDirection) -> Void,
    onMode: @escaping (String, ComicReaderMode) -> Void
  ) {
    page = ServerPageInput(entry: entry)
    self.catalog = catalog
    self.cover = cover
    self.onDirection = onDirection
    self.onMode = onMode
  }

  var body: some View {
    if let model = page.model { content(model) }
  }

  @ViewBuilder private func content(_ model: ServerPresentation) -> some View {
    let form = ServerConnectionForm(
      model: model.form, actions: entry.actions, connect: entry.actions.onConnect,
      cancel: entry.actions.onCancelConnect)
    if let library = model.library {
      if let error = model.error {
        ServerProblemText(problem: serverProblem(entry.sourceType, error, signedIn: true, unreachable: entry.connection.unreachable ?? (entry.connectivity == .Offline ? true : nil)))
      }
      AppSettingsGroup(label: "Server") {
        AppSettingsRow(
          model.address, supporting: model.account, icon: entry.sourceType.navigationIcon(),
          supportingContent: {
            AppStatusPill(model.status.label, tone: model.status.tone)
          },
          trailing: {
            AppTonalButton(owner.editing ? "Done" : "Edit", action: owner.toggleEditing).fixedSize()
          })
        if owner.editing { form.transition(.opacity.combined(with: .move(edge: .top))) }
      }.animation(reduceMotion ? nil : AppMotion.spatial, value: owner.editing)
      let preview = SourceBookPreview(source: entry.sourceType, items: catalog)
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppSectionHeading("Library", count: preview.label)
        if let cover, !preview.sample.isEmpty {
          HStack(spacing: AppLayout.headingGap) {
            ForEach(preview.sample, id: \.id) { item in
              Rectangle().fill(.clear).aspectRatio(2.0 / 3.0, contentMode: .fit).overlay { cover(item) }
                .frame(maxWidth: 84)
            }
          }.accessibilityHidden(true)
        }
        SourceLibraryGroup(model: library, actions: entry.actions)
      }
      if !model.defaults.isEmpty {
        ReadingDefaultsGroup(rows: model.defaults, onDirection: onDirection, onMode: onMode)
      }
    } else {
      SettingsPageLine("Sign in to read your \(entry.sourceType.displayName()) libraries here.")
      form.onAppear { owner.endEditing() }
      SettingsPageLine("Sync, cached covers and reading defaults appear once you are connected.")
    }
  }
}

struct ServerStatus: View {
  @Environment(\.dynamicTypeSize) private var textSize
  let model: ServerStatusPresentation
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      let layout = textSize > .large
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.actionGap))
        : AnyLayout(HStackLayout(spacing: AppLayout.actionGap))
      layout {
        AppStatusPill(model.status.label, tone: model.status.tone).fixedSize(horizontal: textSize <= .large, vertical: true)
        SettingsPageLine(model.signedInLine)
      }
      if let error = model.error {
        ServerProblemText(problem: serverProblem(model.source, error, signedIn: true, unreachable: model.unreachable))
      }
    }
  }
}
