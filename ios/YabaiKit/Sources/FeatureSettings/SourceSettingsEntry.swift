import CoreModel
import Foundation
import YabaiUI

public struct RemoteSourceConnectionUiState: Hashable, Sendable {
  public func needsFirstSync(lastSyncedAt: Int64?) -> Bool {
    hasStoredSession && !isConnecting && lastSyncedAt == nil
  }

  public var source: SourceType
  public var displayName: String
  public var baseUrl: String
  public var backupBaseUrl: String
  public var username: String
  public var password: String
  public var availableLibraries: [Library]
  public var hasStoredSession: Bool
  public var isSessionKnown: Bool
  public var isConnecting: Bool
  public var activeAction: ServerConnectionAction?
  public var syncProgressFraction: Float?
  public var syncProgressLabel: String?
  public var coverPreload: CoverPreloadUiState
  public var message: String? { didSet { unreachable = nil } }
  // nil for legacy messages without an underlying error.
  package var unreachable: Bool?
  public var isError: Bool
  // A successful catalog refresh can still report a progress upload warning via isError.
  package var catalogRefreshFailed = false
  public init(
    source: SourceType,
    displayName: String? = nil,
    baseUrl: String? = nil,
    backupBaseUrl: String? = nil,
    username: String = "",
    password: String = "",
    availableLibraries: [Library] = [],
    hasStoredSession: Bool = false,
    isSessionKnown: Bool = false,
    isConnecting: Bool = false,
    activeAction: ServerConnectionAction? = nil,
    syncProgressFraction: Float? = nil,
    syncProgressLabel: String? = nil,
    coverPreload: CoverPreloadUiState = CoverPreloadUiState(),
    message: String? = nil,
    isError: Bool = false
  ) {
    self.source = source
    self.displayName = displayName ?? source.defaultServerName
    self.baseUrl = baseUrl ?? source.defaultServerUrl
    self.backupBaseUrl = backupBaseUrl ?? source.defaultBackupServerUrl
    self.username = username
    self.password = password
    self.availableLibraries = availableLibraries
    self.hasStoredSession = hasStoredSession
    self.isSessionKnown = isSessionKnown
    self.isConnecting = isConnecting
    self.activeAction = activeAction
    self.syncProgressFraction = syncProgressFraction
    self.syncProgressLabel = syncProgressLabel
    self.coverPreload = coverPreload
    self.message = message
    self.isError = isError
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.source == rhs.source
      && textKey(lhs.displayName) == textKey(rhs.displayName)
      && textKey(lhs.baseUrl) == textKey(rhs.baseUrl)
      && textKey(lhs.backupBaseUrl) == textKey(rhs.backupBaseUrl)
      && textKey(lhs.username) == textKey(rhs.username)
      && textKey(lhs.password) == textKey(rhs.password)
      && lhs.availableLibraries == rhs.availableLibraries
      && lhs.hasStoredSession == rhs.hasStoredSession
      && lhs.isSessionKnown == rhs.isSessionKnown
      && lhs.isConnecting == rhs.isConnecting
      && lhs.activeAction == rhs.activeAction
      && lhs.syncProgressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
        == rhs.syncProgressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
      && lhs.syncProgressLabel.map(textKey) == rhs.syncProgressLabel.map(textKey)
      && lhs.coverPreload == rhs.coverPreload
      && lhs.message.map(textKey) == rhs.message.map(textKey)
      && lhs.isError == rhs.isError
      && lhs.unreachable == rhs.unreachable
      && lhs.catalogRefreshFailed == rhs.catalogRefreshFailed
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.source)
    hasher.combine(textKey(self.displayName))
    hasher.combine(textKey(self.baseUrl))
    hasher.combine(textKey(self.backupBaseUrl))
    hasher.combine(textKey(self.username))
    hasher.combine(textKey(self.password))
    hasher.combine(self.availableLibraries)
    hasher.combine(self.hasStoredSession)
    hasher.combine(self.isSessionKnown)
    hasher.combine(self.isConnecting)
    hasher.combine(self.activeAction)
    hasher.combine(
      self.syncProgressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern })
    hasher.combine(self.syncProgressLabel.map(textKey))
    hasher.combine(self.coverPreload)
    hasher.combine(self.message.map(textKey))
    hasher.combine(self.isError)
    hasher.combine(unreachable)
    hasher.combine(catalogRefreshFailed)
  }
  public var canSubmit: Bool {
    !isConnecting && nonblank(displayName) != nil && nonblank(baseUrl) != nil
      && nonblank(username) != nil && (nonblank(password) != nil || hasStoredSession)
  }
  internal func toFormState() -> ServerConnectionFormState {
    ServerConnectionFormState(
      displayName: displayName, baseUrl: baseUrl, backupBaseUrl: backupBaseUrl,
      username: username, password: password, hasStoredSession: hasStoredSession,
      isConnecting: isConnecting, activeAction: activeAction,
      syncProgressFraction: syncProgressFraction,
      syncProgressLabel: syncProgressLabel, message: message, isError: isError,
      canConnect: canSubmit)
  }
}

extension SourceType {
  fileprivate var defaultServerName: String { self == .LOCAL ? "" : profile.displayName }
  fileprivate var defaultServerUrl: String { profile.defaultServerUrl }
  fileprivate var defaultBackupServerUrl: String { profile.defaultBackupServerUrl }
}

public func orderedSourceSettingsEntries(
  _ entries: [SourceSettingsEntry], sourceOrder: [SourceType]
) -> [SourceSettingsEntry] {
  let order = entries.map(\.sourceType).inRailOrder(sourceOrder)
  return entries.sorted {
    (order.firstIndex(of: $0.sourceType) ?? Int.max)
      < (order.firstIndex(of: $1.sourceType) ?? Int.max)
  }
}

public typealias SignInCompletion = @MainActor @Sendable (Bool) -> Void

public struct RemoteSourceSettingsActions: Sendable {
  public var onDisplayNameChanged: @Sendable (String) -> Void
  public var onBaseUrlChanged: @Sendable (String) -> Void
  public var onBackupBaseUrlChanged: @Sendable (String) -> Void
  public var onUsernameChanged: @Sendable (String) -> Void
  public var onPasswordChanged: @Sendable (String) -> Void
  public var onCancelConnect: @Sendable () -> Void = {}
  public var onConnect: @MainActor @Sendable (@escaping SignInCompletion) -> Void
  public var onSync: @Sendable () -> Void
  public var onFastSync: (@Sendable () -> Void)?
  public var onPreloadCovers: @Sendable () -> Void
  public var onRetryFailedCovers: @Sendable () -> Void
  public var onCancelCoverPreload: @Sendable () -> Void
  public var onClearCoverCache: @Sendable () -> Void
  public init(
    onDisplayNameChanged: @escaping @Sendable (String) -> Void,
    onBaseUrlChanged: @escaping @Sendable (String) -> Void,
    onBackupBaseUrlChanged: @escaping @Sendable (String) -> Void,
    onUsernameChanged: @escaping @Sendable (String) -> Void,
    onPasswordChanged: @escaping @Sendable (String) -> Void,
    onConnect: @escaping @MainActor @Sendable (@escaping SignInCompletion) -> Void,
    onSync: @escaping @Sendable () -> Void,
    onFastSync: (@Sendable () -> Void)? = nil,
    onPreloadCovers: @escaping @Sendable () -> Void,
    onRetryFailedCovers: @escaping @Sendable () -> Void,
    onCancelCoverPreload: @escaping @Sendable () -> Void,
    onClearCoverCache: @escaping @Sendable () -> Void
  ) {
    self.onDisplayNameChanged = onDisplayNameChanged
    self.onBaseUrlChanged = onBaseUrlChanged
    self.onBackupBaseUrlChanged = onBackupBaseUrlChanged
    self.onUsernameChanged = onUsernameChanged
    self.onPasswordChanged = onPasswordChanged
    self.onConnect = onConnect
    self.onSync = onSync
    self.onFastSync = onFastSync
    self.onPreloadCovers = onPreloadCovers
    self.onRetryFailedCovers = onRetryFailedCovers
    self.onCancelCoverPreload = onCancelCoverPreload
    self.onClearCoverCache = onClearCoverCache
  }
}
public struct SourceSettingsEntry: Sendable {
  public var sourceType: SourceType
  public var connection: RemoteSourceConnectionUiState
  public var actions: RemoteSourceSettingsActions
  public var connectivity: SourceConnectivityState
  public var readingDirectionLibraries: [ReadingDirectionLibraryUiState]
  public var readerModeLibraries: [ReaderModeLibraryUiState]
  public var lastSyncedAtEpochMillis: Int64?
  public init(
    sourceType: SourceType,
    connection: RemoteSourceConnectionUiState,
    actions: RemoteSourceSettingsActions,
    connectivity: SourceConnectivityState = .Unknown,
    readingDirectionLibraries: [ReadingDirectionLibraryUiState] = [],
    readerModeLibraries: [ReaderModeLibraryUiState] = [],
    lastSyncedAtEpochMillis: Int64? = nil
  ) {
    self.sourceType = sourceType
    self.connection = connection
    self.actions = actions
    self.connectivity = connectivity
    self.readingDirectionLibraries = readingDirectionLibraries
    self.readerModeLibraries = readerModeLibraries
    self.lastSyncedAtEpochMillis = lastSyncedAtEpochMillis
  }
}
public struct SourceHubStatus: Hashable, Sendable {
  public var label: String
  public var tone: AppStatusTone
  public init(
    label: String,
    tone: AppStatusTone
  ) {
    self.label = label
    self.tone = tone
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label)
      && lhs.tone == rhs.tone
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.label))
    hasher.combine(self.tone)
  }
}

public func remoteSourceHubStatus(
  connection: RemoteSourceConnectionUiState, connectivity: SourceConnectivityState,
  lastSyncedAtEpochMillis: Int64?, nowEpochMillis: Int64 = CoreModel.currentEpochMillis(),
  zone: TimeZone = .current
) -> SourceHubStatus {
  if connection.isConnecting {
    switch connection.activeAction {
    case .connect, nil: return SourceHubStatus(label: "Connecting", tone: .neutral)
    case .sync, .fastSync, .fullSync: return SourceHubStatus(label: "Syncing", tone: .neutral)
    }
  }
  if !connection.hasStoredSession { return SourceHubStatus(label: "Not connected", tone: .neutral) }
  if connectivity == .Offline { return SourceHubStatus(label: "Offline", tone: .neutral) }
  if connectivity == .Checking { return SourceHubStatus(label: "Checking", tone: .neutral) }
  if let lastSyncedAtEpochMillis {
    return SourceHubStatus(
      label:
        "Synced \(formatSettingsShortMoment(lastSyncedAtEpochMillis, nowEpochMillis, zone: zone))",
      tone: .good)
  }
  return SourceHubStatus(label: "Connected", tone: .good)
}
