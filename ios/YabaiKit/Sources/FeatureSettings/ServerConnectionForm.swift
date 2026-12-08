import CoreModel

internal struct ServerConnectionFormState: Hashable, Sendable {
  internal var displayName: String
  internal var baseUrl: String
  internal var backupBaseUrl: String
  internal var username: String
  internal var password: String
  internal var hasStoredSession: Bool
  internal var isConnecting: Bool
  internal var activeAction: ServerConnectionAction?
  internal var syncProgressFraction: Float?
  internal var syncProgressLabel: String?
  internal var message: String?
  internal var isError: Bool
  internal var canConnect: Bool
  internal init(
    displayName: String,
    baseUrl: String,
    backupBaseUrl: String,
    username: String,
    password: String,
    hasStoredSession: Bool,
    isConnecting: Bool,
    activeAction: ServerConnectionAction?,
    syncProgressFraction: Float?,
    syncProgressLabel: String?,
    message: String?,
    isError: Bool,
    canConnect: Bool
  ) {
    self.displayName = displayName
    self.baseUrl = baseUrl
    self.backupBaseUrl = backupBaseUrl
    self.username = username
    self.password = password
    self.hasStoredSession = hasStoredSession
    self.isConnecting = isConnecting
    self.activeAction = activeAction
    self.syncProgressFraction = syncProgressFraction
    self.syncProgressLabel = syncProgressLabel
    self.message = message
    self.isError = isError
    self.canConnect = canConnect
  }
  internal static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.displayName) == textKey(rhs.displayName)
      && textKey(lhs.baseUrl) == textKey(rhs.baseUrl)
      && textKey(lhs.backupBaseUrl) == textKey(rhs.backupBaseUrl)
      && textKey(lhs.username) == textKey(rhs.username)
      && textKey(lhs.password) == textKey(rhs.password)
      && lhs.hasStoredSession == rhs.hasStoredSession
      && lhs.isConnecting == rhs.isConnecting
      && lhs.activeAction == rhs.activeAction
      && lhs.syncProgressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
        == rhs.syncProgressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
      && lhs.syncProgressLabel.map(textKey) == rhs.syncProgressLabel.map(textKey)
      && lhs.message.map(textKey) == rhs.message.map(textKey)
      && lhs.isError == rhs.isError
      && lhs.canConnect == rhs.canConnect
  }
  internal func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.displayName))
    hasher.combine(textKey(self.baseUrl))
    hasher.combine(textKey(self.backupBaseUrl))
    hasher.combine(textKey(self.username))
    hasher.combine(textKey(self.password))
    hasher.combine(self.hasStoredSession)
    hasher.combine(self.isConnecting)
    hasher.combine(self.activeAction)
    hasher.combine(
      self.syncProgressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern })
    hasher.combine(self.syncProgressLabel.map(textKey))
    hasher.combine(self.message.map(textKey))
    hasher.combine(self.isError)
    hasher.combine(self.canConnect)
  }
}

public enum ServerConnectionAction: Hashable, Sendable {
  case connect, sync, fastSync, fullSync
}

internal struct ServerConnectionActionState: Hashable, Sendable {
  internal var showSyncButton: Bool
  internal var activeAction: ServerConnectionAction?
  internal var isBusy: Bool
  internal init(
    showSyncButton: Bool,
    activeAction: ServerConnectionAction?,
    isBusy: Bool
  ) {
    self.showSyncButton = showSyncButton
    self.activeAction = activeAction
    self.isBusy = isBusy
  }
  var canSync: Bool { showSyncButton && !isBusy }
}

internal func buildServerConnectionActionState(state: ServerConnectionFormState)
  -> ServerConnectionActionState
{
  ServerConnectionActionState(
    showSyncButton: state.hasStoredSession,
    activeAction: state.isConnecting ? state.activeAction : nil, isBusy: state.isConnecting)
}
