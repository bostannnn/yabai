import CoreModel
import FeatureNavigation
import SwiftUI
import YabaiUI

/// The server itself, as its row says it: its address, its state and who is signed in.
struct ServerRowPresentation {
  let title: String
  let supporting: String
  let tone: AppStatusTone
  var buttonLabel: String { "\(SourceTopic.account.title), \(title), \(supporting)" }

  init(_ entry: SourceSettingsEntry) {
    let status = serverConnectionStatus(entry.connectivity)
    title = nonblank(settingsHostLabel(entry.connection.baseUrl)) ?? entry.sourceType.displayName()
    supporting = [status.label, serverAccountLine(entry.connection)].compactMap { $0 }.joined(separator: " · ")
    tone = status.tone
  }
}

extension SourceSettingsEntry {
  /// A sync or a connection that went wrong, in the reader's words.
  var problem: ServerProblem? {
    guard connection.hasStoredSession, connection.isError, let message = connection.message else { return nil }
    return serverProblem(
      sourceType, message, signedIn: true,
      unreachable: connection.unreachable ?? (connectivity == .Offline ? true : nil))
  }
}

/// One remote source. Connected: the server, which opens its account, what it holds, then the rows that sync it
/// and open its covers and reading defaults. Not connected, it is the sign-in form.
struct SourceSettingsPage: View {
  let entry: SourceSettingsEntry
  var catalog: [ReadableItem] = []
  var cover: (@MainActor (ReadableItem) -> AnyView)? = nil
  let onOpen: (SourceTopic) -> Void

  var body: some View {
    if entry.connection.hasStoredSession {
      // It says so here, above everything it affects.
      if let problem = entry.problem { ServerProblemText(problem: problem) }
      ServerRow(model: ServerRowPresentation(entry), source: entry.sourceType) { onOpen(.account) }
      SourceLibraryPreview(source: entry.sourceType, catalog: catalog, cover: cover)
      SourceActionRows(model: SourceActionsPresentation(entry), actions: entry.actions, onOpen: onOpen)
    } else {
      SourceSignIn(entry: entry)
    }
  }
}

/// A server you haven't signed in to: whose page this is, what signing in brings, and the form.
private struct SourceSignIn: View {
  let entry: SourceSettingsEntry
  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    let layout = textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.gridGap))
      : AnyLayout(HStackLayout(spacing: AppLayout.gridGap))
    layout {
      SourceMark(entry.sourceType)
      SettingsPageLine(
        "Sign in to read your \(entry.sourceType.displayName()) library here and keep your place on every device.")
    }.frame(maxWidth: LoopSettingsLayout.formWidth, alignment: .leading)
    ServerConnectionForm(
      model: .init(entry.connection), actions: entry.actions, connect: entry.actions.onConnect,
      cancel: entry.actions.onCancelConnect)
  }
}

/// Follows one reconnect from its button to its end. The app applies the tap a moment later, so only a change in
/// the connection counts as an answer.
@MainActor @Observable final class SourceAccountOwner {
  private(set) var submitted = false
  func submit() { submitted = true }
  func cancel() { submitted = false }
  /// True once, when the reconnect worked.
  func ended(_ connection: RemoteSourceConnectionUiState) -> Bool {
    guard submitted, !connection.isConnecting else { return false }
    submitted = false
    return connection.hasStoredSession && !connection.isError
  }
}

/// Edit account: the saved server in the sign-in form. A reconnect that works closes the page (`done`); one that
/// doesn't says why and keeps what you typed.
struct SourceAccountPage: View {
  let entry: SourceSettingsEntry
  let done: () -> Void
  @State private var owner = SourceAccountOwner()

  private struct Phase: Equatable {
    let connecting, stored, error: Bool
    init(_ connection: RemoteSourceConnectionUiState) {
      connecting = connection.isConnecting
      stored = connection.hasStoredSession
      error = connection.isError
    }
  }

  var body: some View {
    ServerConnectionForm(
      model: .init(entry.connection), actions: entry.actions,
      connect: {
        owner.submit()
        entry.actions.onConnect()
      },
      cancel: {
        owner.cancel()
        entry.actions.onCancelConnect()
      }
    ).onChange(of: Phase(entry.connection)) {
      if owner.ended(entry.connection) { done() }
    }
  }
}

/// The whole row opens the account.
private struct ServerRow: View {
  let model: ServerRowPresentation
  let source: SourceType
  let edit: () -> Void
  @Environment(\.loopColors) private var colors

  var body: some View {
    AppSettingsGroup {
      AppSettingsRow(
        model.title, supporting: model.supporting, onClick: edit, showChevron: false,
        buttonLabel: model.buttonLabel, supportingTone: model.tone,
        trailing: { AppIcon(.Edit).foregroundStyle(colors.action) },
        // A row's leading slot is made for a drag handle, which overhangs its line; the mark stands on it.
        leading: { SourceMark(source).padding(.leading, AppLayout.headingGap) })
    }
  }
}

private struct SourceLibraryPreview: View {
  let source: SourceType
  let catalog: [ReadableItem]
  let cover: (@MainActor (ReadableItem) -> AnyView)?

  var body: some View {
    let preview = SourceBookPreview(source: source, items: catalog)
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      AppSectionHeading("Library", count: preview.label)
      if let cover, !preview.sample.isEmpty {
        HStack(spacing: AppLayout.headingGap) {
          ForEach(preview.sample, id: \.id) { item in
            SettingsJacket(item: item, cover: cover).frame(maxWidth: LoopSettingsLayout.previewCoverWidth)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
      }
    }
  }
}

/// A book's cover in the two by three frame every settings page gives it.
struct SettingsJacket: View {
  let item: ReadableItem
  let cover: @MainActor (ReadableItem) -> AnyView
  var body: some View {
    Rectangle().fill(.clear).aspectRatio(2.0 / 3.0, contentMode: .fit).overlay { cover(item) }
  }
}
