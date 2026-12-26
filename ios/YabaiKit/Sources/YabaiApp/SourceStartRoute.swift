import AppCore
import CoreModel
import DataRepository
import FeatureNavigation
import FeatureSettings
import SwiftUI
import YabaiUI

struct SourceStartRequest: Hashable, Sendable {
  let mode: SourceStartMode
  var server: SourceType? = nil
  var saved: String {
    let name = switch mode {
    case .firstLaunch: "FirstLaunch"
    case .addSource: "AddSource"
    case .reconnect: "Reconnect"
    }
    return name + ":" + (server?.rawValue ?? "")
  }
}

extension SourceSettingsEntry {
  func forRequest(_ request: SourceStartRequest) -> Self {
    guard request.mode == .reconnect, request.server == sourceType,
      !connection.isConnecting, !connection.isError else { return self }
    var entry = self
    entry.connection.message = nil
    for address in [connection.baseUrl, connection.backupBaseUrl] {
      if case .valid(_, let warning?) = validateServerBaseUrl(baseUrl: address) {
        entry.connection.message = warning
        break
      }
    }
    return entry
  }
}

enum InvalidStartRequest: Error { case missingSeparator, unknownMode }

func restoreSourceStartRequest(_ saved: String) throws -> SourceStartRequest? {
  if saved.isEmpty { return nil }
  let parts = saved.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
  guard let name = parts.first, parts.count == 2, let value = parts.last else {
    throw InvalidStartRequest.missingSeparator
  }
  let server = SourceType.allCases.first { textEquals($0.rawValue, String(value)) }
  if !value.isEmpty && server == nil { return nil }
  let mode: SourceStartMode
  if textEquals(String(name), "FirstLaunch") {
    mode = .firstLaunch
  } else if textEquals(String(name), "AddSource") {
    mode = .addSource
  } else if textEquals(String(name), "Reconnect") {
    mode = .reconnect
  } else {
    throw InvalidStartRequest.unknownMode
  }
  return .init(mode: mode, server: server)
}

@MainActor @Observable final class SourceStartRoute {
  private let preferences: UserDefaults?
  private(set) var resolved: Bool
  var request: SourceStartRequest? {
    didSet { if oldValue != request { cancelImport() } }
  }
  private(set) var importing = false
  @ObservationIgnored private var currentImport: Task<Void, Error>?
  @ObservationIgnored private var importID: UUID?

  init(preferences: UserDefaults? = UserDefaults(suiteName: "first_launch"), saved: String? = nil) {
    self.preferences = preferences
    resolved = preferences?.bool(forKey: "done") == true
    // First launch always goes through the current session gate.
    if let saved, let restored = try? restoreSourceStartRequest(saved), restored.mode != .firstLaunch
    {
      request = restored
      resolved = true
    }
  }

  func resolve(_ ui: AppUiState) {
    guard !resolved else { return }
    // Unknown Keychain state is not an empty set of servers.
    if ui.orderedRemoteConnections().contains(where: \.hasStoredSession) { resolved = true }
    guard !resolved, let servers = knownConnectedServers(sessions: ui.serverSessions) else {
      return
    }
    resolved = true
    if servers.isEmpty { request = .init(mode: .firstLaunch) }
  }

  // The root picker stays mounted over both setup and the Library. Dismissing
  // Files without choosing a book must not consume the first-launch choice.
  func picked(_ url: URL, owner: AppViewModel) {
    guard request != nil else {
      owner.onDocumentImported(url)
      return
    }
    guard !importing else { return }
    let id = UUID()
    importID = id
    importing = true
    currentImport = owner.importFromSetup(url) { [weak self] opened in
      guard let self, importID == id else { return }
      importing = false
      currentImport = nil
      importID = nil
      if opened { finish() }
    }
  }

  func cancelImport() {
    importID = nil
    currentImport?.cancel()
    currentImport = nil
    importing = false
  }

  func markDone() { preferences?.set(true, forKey: "done") }
  func finish() {
    markDone()
    resolved = true
    request = nil
  }
}

struct SourceStartHost: View {
  let frame: PhoneFrame
  let request: SourceStartRequest

  var body: some View {
    if frame.start.importing {
      AppScreenHost {
        AppEmptyState(
          "Importing book", body: "Preparing your offline copy.",
          drawing: { AppCircularProgress().accessibilityHidden(true) },
          actions: { AppButton("Cancel", action: frame.start.cancelImport) })
      }.appDynamicType()
    } else {
      choices
    }
  }

  private var choices: some View {
    let owner = frame.graph.owner
    return SourceStartFlow(
      mode: request.mode, servers: frame.servers(settings: false).map { $0.forRequest(request) },
      onImportFile: frame.files.present,
      onServerConnected: { source in
        frame.start.markDone()
        let ui = owner.uiState
        if ui.navigationConnectedServers.allSatisfy({ $0 == source }) {
          owner.reorderSources([source] + ui.sourceOrder.filter { $0 != source })
        }
      },
      onOpenLibrary: {
        frame.start.finish()
        owner.openLibrarySource($0)
      },
      onClose: {
        frame.start.finish()
        if request.mode == .firstLaunch { owner.openLibrarySource(.LOCAL) }
      }, initialServer: request.server,
      catalog: owner.uiState.items, cover: frame.library.lists.cover)
  }
}
