import AppCore
import CoreModel
import DataRepository
import Synchronization
import Testing

struct RemoteCoordinatorSupportTest {
  @Test("refreshed remote connection state matches normalized stored session")
  func refreshedRemoteConnectionStateMatchesNormalizedStoredSession() {
    let connection = TestConnection(
      displayName: "Server",
      baseUrl: "https://example.com/",
      username: " reader "
    )
    let refreshed = refreshedRemoteConnectionState(
      connection: connection,
      baseUrl: connection.baseUrl,
      username: connection.username,
      copyHasStoredSession: { currentConnection, hasStoredSession in
        currentConnection.copy { $0.hasStoredSession = hasStoredSession }
      },
      matchingStoredSession: { baseUrl, username in
        TestStoredSession(
          displayName: "Saved",
          baseUrl: baseUrl,
          username: username,
          accessToken: "access-token",
          apiKey: "api-key"
        )
      }
    )

    #expect(refreshed.hasStoredSession)
  }

  @Test("refreshed remote connection state clears stored flag for invalid input")
  func refreshedRemoteConnectionStateClearsStoredFlagForInvalidInput() {
    let refreshed = refreshedRemoteConnectionState(
      connection: TestConnection(
        displayName: "Server",
        baseUrl: "example.com",
        username: "",
        hasStoredSession: true
      ),
      baseUrl: "example.com",
      username: "",
      copyHasStoredSession: { currentConnection, hasStoredSession in
        currentConnection.copy { $0.hasStoredSession = hasStoredSession }
      },
      matchingStoredSession: { _, _ -> TestStoredSession? in nil }
    )

    #expect(!refreshed.hasStoredSession)
  }

  @Test("refreshed remote connection state matches stored session when address sets overlap")
  func refreshedRemoteConnectionStateMatchesStoredSessionWhenAddressSetsOverlap() {
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "https://primary.example.com",
      backupBaseUrl: "https://backup.example.com",
      activeBaseUrl: "https://backup.example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    let refreshed = refreshedRemoteConnectionState(
      connection: TestConnection(
        displayName: "Server",
        baseUrl: "https://backup.example.com",
        username: " reader "
      ),
      baseUrl: "https://backup.example.com",
      backupBaseUrl: "https://tailscale.example.com",
      username: " reader ",
      copyHasStoredSession: { currentConnection, hasStoredSession in
        currentConnection.copy { $0.hasStoredSession = hasStoredSession }
      },
      matchingStoredSession: { baseUrl, backupBaseUrl, username in
        savedSession.matchesServerIdentity(
          baseUrl: baseUrl,
          backupBaseUrl: backupBaseUrl,
          username: username
        ) ? savedSession : nil
      }
    )

    #expect(refreshed.hasStoredSession)
  }

  @Test("refreshed remote connection state ignores overlap through active address only")
  func refreshedRemoteConnectionStateIgnoresOverlapThroughActiveAddressOnly() {
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "https://primary.example.com",
      backupBaseUrl: "https://backup.example.com",
      activeBaseUrl: "https://tailscale-old.example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    let refreshed = refreshedRemoteConnectionState(
      connection: TestConnection(
        displayName: "Server",
        baseUrl: "https://tailscale-old.example.com",
        username: " reader "
      ),
      baseUrl: "https://tailscale-old.example.com",
      backupBaseUrl: "https://tailscale-new.example.com",
      username: " reader ",
      copyHasStoredSession: { currentConnection, hasStoredSession in
        currentConnection.copy { $0.hasStoredSession = hasStoredSession }
      },
      matchingStoredSession: { baseUrl, backupBaseUrl, username in
        savedSession.matchesServerIdentity(
          baseUrl: baseUrl,
          backupBaseUrl: backupBaseUrl,
          username: username
        ) ? savedSession : nil
      }
    )

    #expect(!refreshed.hasStoredSession)
  }

  @Test("prepare remote connect input reuses saved session when password is blank")
  func prepareRemoteConnectInputReusesSavedSessionWhenPasswordIsBlank() {
    let connection = TestConnection(
      displayName: " Home Server ",
      baseUrl: "https://example.com/",
      username: " reader "
    )
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "https://example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    let result = prepareRemoteConnectInput(
      connection: connection,
      displayName: connection.displayName,
      baseUrl: connection.baseUrl,
      username: connection.username,
      password: "",
      invalidConnection: { message in
        connection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      matchingStoredSession: { _, _ in savedSession },
      missingRequiredFieldsMessage: "Missing required fields.",
      missingCredentialMessage: "Missing credentials."
    )

    guard case .ready(let input) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(input.displayName == "Home Server")
    #expect(input.baseUrl == "https://example.com")
    #expect(input.username == "reader")
    #expect(input.password == nil)
    #expect(input.savedSession == savedSession)
  }

  @Test("prepare remote connect input reuses saved session when primary and backup are swapped")
  func prepareRemoteConnectInputReusesSavedSessionWhenPrimaryAndBackupAreSwapped() {
    let connection = TestConnection(
      displayName: " Home Server ",
      baseUrl: "https://backup.example.com/",
      username: " reader "
    )
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "https://primary.example.com",
      backupBaseUrl: "https://backup.example.com",
      activeBaseUrl: "https://backup.example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    let result = prepareRemoteConnectInput(
      connection: connection,
      displayName: connection.displayName,
      baseUrl: connection.baseUrl,
      backupBaseUrl: "https://primary.example.com/",
      username: connection.username,
      password: "",
      invalidConnection: { message in
        connection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      matchingStoredSession: { baseUrl, backupBaseUrl, username in
        savedSession.matchesServerIdentity(
          baseUrl: baseUrl,
          backupBaseUrl: backupBaseUrl,
          username: username
        ) ? savedSession : nil
      },
      missingRequiredFieldsMessage: "Missing required fields.",
      missingCredentialMessage: "Missing credentials."
    )

    guard case .ready(let input) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(input.baseUrl == "https://backup.example.com")
    #expect(input.backupBaseUrl == "https://primary.example.com")
    #expect(input.activeBaseUrl == "https://backup.example.com")
    #expect(input.savedSession == savedSession)
    #expect(input.password == nil)
  }

  @Test("prepare remote connect input drops saved active address when it is no longer configured")
  func prepareRemoteConnectInputDropsSavedActiveAddressWhenItIsNoLongerConfigured() {
    let connection = TestConnection(
      displayName: " Home Server ",
      baseUrl: "https://primary.example.com/",
      username: " reader "
    )
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "https://primary.example.com",
      backupBaseUrl: "https://tailscale-old.example.com",
      activeBaseUrl: "https://tailscale-old.example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    let result = prepareRemoteConnectInput(
      connection: connection,
      displayName: connection.displayName,
      baseUrl: connection.baseUrl,
      backupBaseUrl: "https://tailscale-new.example.com/",
      username: connection.username,
      password: "",
      invalidConnection: { message in
        connection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      matchingStoredSession: { baseUrl, backupBaseUrl, username in
        savedSession.matchesServerIdentity(
          baseUrl: baseUrl,
          backupBaseUrl: backupBaseUrl,
          username: username
        ) ? savedSession : nil
      },
      missingRequiredFieldsMessage: "Missing required fields.",
      missingCredentialMessage: "Missing credentials."
    )

    guard case .ready(let input) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(input.baseUrl == "https://primary.example.com")
    #expect(input.backupBaseUrl == "https://tailscale-new.example.com")
    #expect(input.activeBaseUrl == nil)
    #expect(input.savedSession == savedSession)
  }

  @Test("prepare remote connect input allows http with cleartext warning")
  func prepareRemoteConnectInputAllowsHttpWithCleartextWarning() {
    let connection = TestConnection(
      displayName: " Home Server ",
      baseUrl: "http://192.168.1.20:8080/",
      username: " reader "
    )

    let result = prepareRemoteConnectInput(
      connection: connection,
      displayName: connection.displayName,
      baseUrl: connection.baseUrl,
      username: connection.username,
      password: "secret",
      invalidConnection: { message in
        connection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      matchingStoredSession: { _, _ -> TestStoredSession? in nil },
      missingRequiredFieldsMessage: "Missing required fields.",
      missingCredentialMessage: "Missing credentials."
    )

    guard case .ready(let input) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(input.baseUrl == "http://192.168.1.20:8080")
    #expect(input.cleartextWarningMessage == HTTP_WARNING_MESSAGE)
  }

  @Test("prepare remote connect input allows public http")
  func prepareRemoteConnectInputAllowsPublicHttp() {
    let connection = TestConnection(
      displayName: "Public Server",
      baseUrl: "http://example.com",
      username: "reader"
    )

    let result = prepareRemoteConnectInput(
      connection: connection,
      displayName: connection.displayName,
      baseUrl: connection.baseUrl,
      username: connection.username,
      password: "secret",
      invalidConnection: { message in
        connection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      matchingStoredSession: { _, _ -> TestStoredSession? in nil },
      missingRequiredFieldsMessage: "Missing required fields.",
      missingCredentialMessage: "Missing credentials."
    )

    guard case .ready(let input) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(input.baseUrl == "http://example.com")
    #expect(input.cleartextWarningMessage == HTTP_WARNING_MESSAGE)
  }

  @Test("prepare remote connect input warns when backup url uses http")
  func prepareRemoteConnectInputWarnsWhenBackupUrlUsesHttp() {
    let connection = TestConnection(
      displayName: "Public Server",
      baseUrl: "https://example.com",
      username: "reader"
    )

    let result = prepareRemoteConnectInput(
      connection: connection,
      displayName: connection.displayName,
      baseUrl: connection.baseUrl,
      backupBaseUrl: "http://backup.example.com",
      username: connection.username,
      password: "secret",
      invalidConnection: { message in
        connection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      matchingStoredSession: { _, _, _ -> TestStoredSession? in nil },
      missingRequiredFieldsMessage: "Missing required fields.",
      missingCredentialMessage: "Missing credentials."
    )

    guard case .ready(let input) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(input.baseUrl == "https://example.com")
    #expect(input.backupBaseUrl == "http://backup.example.com")
    #expect(input.cleartextWarningMessage == HTTP_WARNING_MESSAGE)
  }

  @Test("connection success message includes cleartext warning")
  func connectionSuccessMessageIncludesCleartextWarning() {
    #expect(
      connectionSuccessMessage(
        message: "Connected.",
        cleartextWarningMessage: HTTP_WARNING_MESSAGE
      ) == "Connected. \(HTTP_WARNING_MESSAGE)")
  }

  @Test("prepare remote connect input surfaces saved session validation failure")
  func prepareRemoteConnectInputSurfacesSavedSessionValidationFailure() {
    let connection = TestConnection(
      displayName: "Server",
      baseUrl: "https://example.com",
      username: "reader"
    )

    let result = prepareRemoteConnectInput(
      connection: connection,
      displayName: connection.displayName,
      baseUrl: connection.baseUrl,
      username: connection.username,
      password: "",
      invalidConnection: { message in
        connection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      matchingStoredSession: { _, _ in
        TestStoredSession(
          displayName: "Saved",
          baseUrl: "https://example.com",
          username: "reader",
          accessToken: "saved-access-token",
          apiKey: nil
        )
      },
      missingRequiredFieldsMessage: "Missing required fields.",
      missingCredentialMessage: "Missing credentials.",
      validateSavedSession: { savedSession, password in
        if password == nil && nonblank(savedSession?.apiKey) == nil {
          "Saved session needs refresh."
        } else {
          nil
        }
      }
    )

    guard case .invalid(let invalid) = result else {
      Issue.record("Expected invalid")
      return
    }
    #expect(invalid.message == "Saved session needs refresh.")
    #expect(invalid.isError)
  }

  @Test("prepare remote refresh input accepts saved public http session")
  func prepareRemoteRefreshInputAcceptsSavedPublicHttpSession() {
    let connection = TestConnection()
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "https://example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: nil
    )

    let result = prepareRemoteRefreshInput(
      connection: connection,
      storedSession: savedSession,
      restoreConnection: { currentConnection, session in
        currentConnection.copy {
          $0.displayName = session.displayName
          $0.baseUrl = session.baseUrl
          $0.username = session.username
          $0.hasStoredSession = true
        }
      },
      refreshedConnectionState: { restoredConnection in
        restoredConnection.copy { $0.message = "Refreshed" }
      },
      invalidConnection: { currentConnection, message in
        currentConnection.copy {
          $0.message = message
          $0.isError = true
        }
      },
      validateStoredSession: { session in
        if nonblank(session.apiKey) == nil {
          "Saved session needs refresh."
        } else {
          nil
        }
      }
    )

    guard case .invalid(let invalid) = result else {
      Issue.record("Expected invalid")
      return
    }
    #expect(invalid.displayName == "Saved")
    #expect(invalid.baseUrl == "https://example.com")
    #expect(invalid.username == "reader")
    #expect(invalid.hasStoredSession)
    #expect(invalid.message == "Saved session needs refresh.")
  }

  @Test("prepare remote refresh input warns for stored public http session")
  func prepareRemoteRefreshInputWarnsForStoredPublicHttpSession() {
    let connection = TestConnection()
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "http://example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    let result = prepareRemoteRefreshInput(
      connection: connection,
      storedSession: savedSession,
      restoreConnection: { currentConnection, session in
        currentConnection.copy {
          $0.displayName = session.displayName
          $0.baseUrl = session.baseUrl
          $0.username = session.username
          $0.hasStoredSession = true
        }
      },
      refreshedConnectionState: { restoredConnection in
        restoredConnection.copy { $0.message = "Refreshed" }
      },
      invalidConnection: { currentConnection, message in
        currentConnection.copy {
          $0.message = message
          $0.isError = true
        }
      }
    )

    guard case .ready(let readyConnection, let readySession, let warning) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(readyConnection.displayName == "Saved")
    #expect(readyConnection.baseUrl == "http://example.com")
    #expect(readyConnection.username == "reader")
    #expect(readyConnection.hasStoredSession)
    #expect(readyConnection.message == "Refreshed")
    #expect(readySession == savedSession)
    #expect(warning == HTTP_WARNING_MESSAGE)
  }

  @Test("prepare remote refresh input warns when stored backup url uses http")
  func prepareRemoteRefreshInputWarnsWhenStoredBackupUrlUsesHttp() {
    let connection = TestConnection()
    let savedSession = TestStoredSession(
      displayName: "Saved",
      baseUrl: "https://example.com",
      backupBaseUrl: "http://backup.example.com",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    let result = prepareRemoteRefreshInput(
      connection: connection,
      storedSession: savedSession,
      restoreConnection: { currentConnection, session in
        currentConnection.copy {
          $0.displayName = session.displayName
          $0.baseUrl = session.baseUrl
          $0.username = session.username
          $0.hasStoredSession = true
        }
      },
      refreshedConnectionState: { restoredConnection in
        restoredConnection.copy { $0.message = "Refreshed" }
      },
      invalidConnection: { currentConnection, message in
        currentConnection.copy {
          $0.message = message
          $0.isError = true
        }
      }
    )

    guard case .ready(_, let readySession, let warning) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(readySession == savedSession)
    #expect(warning == HTTP_WARNING_MESSAGE)
  }

  @Test("persist remote session falls back to updated saved session metadata")
  func persistRemoteSessionFallsBackToUpdatedSavedSessionMetadata() async throws {
    let store = TestStoredSessionStore()
    let fallbackSession = TestStoredSession(
      displayName: "Old Name",
      baseUrl: "https://old.example.com",
      username: "old-user",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    try await persistRemoteSession(
      sessionStore: store,
      session: Optional<String>.none,
      fallbackSession: fallbackSession,
      displayName: "New Name",
      baseUrl: "https://new.example.com",
      username: "new-user",
      toStoredSession: { _, _, _, _ in fatalError("Unexpected") },
      restoreFallbackSession: { savedSession, displayName, baseUrl, username in
        savedSession.copy {
          $0.displayName = displayName
          $0.baseUrl = baseUrl
          $0.username = username
        }
      }
    )

    #expect(store.sessionFlow.value?.displayName == "New Name")
    #expect(store.sessionFlow.value?.baseUrl == "https://new.example.com")
    #expect(store.sessionFlow.value?.username == "new-user")
    #expect(store.sessionFlow.value?.accessToken == "saved-access-token")
    #expect(store.sessionFlow.value?.apiKey == "saved-api-key")
  }
}

private struct TestConnection: Equatable, Sendable, ModelCopying {
  var displayName: String = ""
  var baseUrl: String = ""
  var username: String = ""
  var hasStoredSession: Bool = false
  var message: String? = nil
  var isError: Bool = false
}

private struct TestStoredSession: StoredSourceSession, ModelCopying {
  var displayName: String
  var baseUrl: String
  var backupBaseUrl: String? = nil
  var activeBaseUrl: String? = nil
  var username: String
  var accessToken: String
  var apiKey: String?
  var refreshToken: String? = nil
  var sourceType: SourceType { .KAVITA }
}

private final class TestStoredSessionStore: SourceSessionStore {
  let sessionFlow = CurrentValueFlow<TestStoredSession?>(nil)
  private let saved = Mutex<[TestStoredSession]>([])
  var saves: [TestStoredSession] { saved.withLock { $0 } }
  func save(session: TestStoredSession) async throws {
    saved.withLock { $0.append(session) }
    sessionFlow.set(session)
  }
  func clear() async throws { sessionFlow.set(nil) }
}

struct RemoteCoordinatorSupportAddedTest {
  @Test func addedConnectValidationOrderAndMissingFields() {
    var calls: [String] = []
    func prepare(
      _ url: String, _ backup: String, _ name: String, _ user: String, _ password: String
    )
      -> RemoteConnectionInputPreparation<String, TestStoredSession>
    {
      prepareRemoteConnectInput(
        connection: "original", displayName: name, baseUrl: url, backupBaseUrl: backup,
        username: user, password: password, invalidConnection: { $0 },
        matchingStoredSession: { _, _, _ in
          calls.append("match")
          return nil
        },
        missingRequiredFieldsMessage: "fields", missingCredentialMessage: "credentials",
        validateSavedSession: { _, _ in
          calls.append("validate")
          return nil
        })
    }
    #expect(prepare("bad", "bad", "", "", "") == .invalid(connection: SERVER_URL_SCHEME_MESSAGE))
    #expect(calls.isEmpty)
    #expect(
      prepare("https://example.com", "bad", "", "", "")
        == .invalid(connection: SERVER_URL_SCHEME_MESSAGE))
    #expect(calls.isEmpty)
    #expect(
      prepare("https://example.com", "", " \t", "user", "secret") == .invalid(connection: "fields"))
    #expect(
      prepare("https://example.com", "", "name", " \n", "secret") == .invalid(connection: "fields"))
    #expect(calls.isEmpty)
    #expect(
      prepare("https://example.com", " \t", "name", "user", " \t")
        == .invalid(connection: "credentials"))
    #expect(calls == ["match"])
  }

  @Test func addedConnectPasswordKeepsWhitespaceButDiscardsMatchedSession() {
    var calls: [String] = []
    let saved = savedSession()
    let result: RemoteConnectionInputPreparation<String, TestStoredSession> =
      prepareRemoteConnectInput(
        connection: "original", displayName: "\u{a0}Name\u{a0}", baseUrl: "https://example.com/",
        backupBaseUrl: " \t", username: " reader ", password: " secret ", invalidConnection: { $0 },
        matchingStoredSession: { url, backup, username in
          calls.append("match")
          #expect(url == "https://example.com" && backup == nil && username == "reader")
          return saved
        }, missingRequiredFieldsMessage: "fields", missingCredentialMessage: "credentials",
        validateSavedSession: { session, password in
          calls.append("validate")
          #expect(session == nil && password == " secret ")
          return nil
        })
    guard case .ready(let input) = result else {
      Issue.record("Expected ready")
      return
    }
    #expect(input.displayName == "Name")
    #expect(input.password == " secret ")
    #expect(input.savedSession == nil && input.activeBaseUrl == nil && input.backupBaseUrl == nil)
    #expect(calls == ["match", "validate"])
  }

  @Test func addedRefreshBlankUserSkipsMatchAndInvalidBackupNormalizesToNil() {
    var matches = 0
    for username in [" \t", "reader"] {
      let result = refreshedRemoteConnectionState(
        connection: false, baseUrl: "https://example.com/", backupBaseUrl: "bad",
        username: username,
        copyHasStoredSession: { _, flag in flag },
        matchingStoredSession: { url, backup, user -> TestStoredSession? in
          matches += 1
          #expect(url == "https://example.com" && backup == nil && user == "reader")
          return savedSession()
        })
      #expect(result == (username == "reader"))
    }
    #expect(matches == 1)
  }

  @Test func addedRemoteRefreshMissingAndInvalidSessionsKeepCallOrder() {
    var calls: [String] = []
    func prepare(_ session: TestStoredSession?) -> StoredSessionRefreshInputPreparation<
      String, TestStoredSession
    > {
      prepareRemoteRefreshInput(
        connection: "initial", storedSession: session,
        restoreConnection: { _, _ in
          calls.append("restore")
          return "restored"
        },
        refreshedConnectionState: { _ in
          calls.append("refresh")
          return "refreshed"
        },
        invalidConnection: { connection, message in
          calls.append("invalid")
          return connection + ":" + message
        },
        validateStoredSession: { _ in
          calls.append("validate")
          return nil
        })
    }
    #expect(prepare(nil) == .missingSession)
    #expect(calls.isEmpty)
    let badPrimary = savedSession().copy { $0.baseUrl = "bad" }
    #expect(prepare(badPrimary) == .invalid(connection: "restored:" + SERVER_URL_SCHEME_MESSAGE))
    #expect(calls == ["restore", "invalid"])
    calls = []
    let badBackup = savedSession().copy { $0.backupBaseUrl = "bad" }
    #expect(prepare(badBackup) == .invalid(connection: "restored:" + SERVER_URL_SCHEME_MESSAGE))
    #expect(calls == ["restore", "invalid"])
    calls = []
    let saved = savedSession()
    #expect(
      prepare(saved)
        == .ready(connection: "refreshed", session: saved, cleartextWarningMessage: nil))
    #expect(calls == ["restore", "validate", "refresh"])
  }

  @Test func addedPersistUsesCurrentRenewedSessionForOverlappingAccount() async throws {
    let store = TestStoredSessionStore()
    let fallback = savedSession()
    let renewed = fallback.copy {
      $0.baseUrl = "https://backup.example.com"
      $0.backupBaseUrl = fallback.baseUrl
      $0.accessToken = "renewed"
    }
    store.sessionFlow.set(renewed)
    try await persistRemoteSession(
      sessionStore: store, session: Optional<String>.none, fallbackSession: fallback,
      displayName: "new", baseUrl: "https://new.example.com",
      backupBaseUrl: "https://new-backup.example.com",
      activeBaseUrl: "https://new-backup.example.com", username: "new-user",
      toStoredSession: { _, _, _, _, _, _ in fatalError("Unexpected conversion") },
      restoreFallbackSession: { session, name, url, backup, active, username in
        #expect(session == renewed)
        return session.copy {
          $0.displayName = name
          $0.baseUrl = url
          $0.backupBaseUrl = backup
          $0.activeBaseUrl = active
          $0.username = username
        }
      })
    #expect(store.saves.count == 1)
    #expect(store.sessionFlow.value?.accessToken == "renewed")
    #expect(store.sessionFlow.value?.displayName == "new")
    #expect(store.sessionFlow.value?.baseUrl == "https://new.example.com")
    #expect(store.sessionFlow.value?.backupBaseUrl == "https://new-backup.example.com")
    #expect(store.sessionFlow.value?.activeBaseUrl == "https://new-backup.example.com")
    #expect(store.sessionFlow.value?.username == "new-user")
  }

  @Test func addedPersistDoesNotReuseDifferentCurrentAccount() async throws {
    let fallback = savedSession()
    for different in [
      fallback.copy { $0.username = "someone-else" },
      fallback.copy { $0.baseUrl = "https://other.example.com" },
    ] {
      let store = TestStoredSessionStore()
      store.sessionFlow.set(different)
      try await persistRemoteSession(
        sessionStore: store, session: Optional<String>.none, fallbackSession: fallback,
        displayName: "new", baseUrl: fallback.baseUrl, username: fallback.username,
        toStoredSession: { _, _, _, _ in fatalError("Unexpected conversion") },
        restoreFallbackSession: { session, _, _, _ in
          #expect(session == fallback)
          return session
        })
      #expect(store.saves == [fallback])
    }
  }

  @Test func addedPersistNewSessionWinsAndNothingDoesNotSave() async throws {
    let store = TestStoredSessionStore()
    let fallback = savedSession()
    var conversions = 0
    for activeSession in [nil, "new-token"] as [String?] {
      try await persistRemoteSession(
        sessionStore: store, session: activeSession,
        fallbackSession: activeSession == nil ? nil : fallback,
        displayName: "new", baseUrl: "https://new.example.com",
        backupBaseUrl: "https://backup.example.com",
        activeBaseUrl: "https://backup.example.com", username: "new-user",
        toStoredSession: { token, name, url, backup, active, username in
          conversions += 1
          return TestStoredSession(
            displayName: name, baseUrl: url, backupBaseUrl: backup,
            activeBaseUrl: active, username: username, accessToken: token, apiKey: nil)
        }, restoreFallbackSession: { _, _, _, _, _, _ in fatalError("Unexpected restore") })
      #expect(store.saves.count == (activeSession == nil ? 0 : 1))
    }
    #expect(conversions == 1)
    #expect(
      store.sessionFlow.value
        == TestStoredSession(
          displayName: "new", baseUrl: "https://new.example.com",
          backupBaseUrl: "https://backup.example.com", activeBaseUrl: "https://backup.example.com",
          username: "new-user", accessToken: "new-token", apiKey: nil))
  }

  @Test func addedPersistFourArgumentConversionForNewSession() async throws {
    let store = TestStoredSessionStore()
    try await persistRemoteSession(
      sessionStore: store, session: "token", fallbackSession: nil, displayName: "new",
      baseUrl: "https://new.example.com", username: "new-user",
      toStoredSession: { token, name, url, user in
        TestStoredSession(
          displayName: name, baseUrl: url, username: user, accessToken: token, apiKey: nil)
      }, restoreFallbackSession: { _, _, _, _ in fatalError("Unexpected restore") })
    #expect(
      store.saves == [
        TestStoredSession(
          displayName: "new", baseUrl: "https://new.example.com",
          username: "new-user", accessToken: "token", apiKey: nil)
      ])
  }

  @Test func addedPersistPropagatesSaveFailureAndCancellation() async {
    for cancellation in [false, true] {
      let store = FailingSessionStore(cancellation: cancellation)
      do {
        try await persistRemoteSession(
          sessionStore: store, session: "token", fallbackSession: nil, displayName: "name",
          baseUrl: "https://example.com", username: "reader",
          toStoredSession: { _, _, _, _ in savedSession() },
          restoreFallbackSession: { _, _, _, _ in fatalError("Unexpected restore") })
        Issue.record("Expected save failure")
      } catch {
        #expect(cancellation ? error is CancellationError : error is SaveFailure)
      }
      #expect(store.attempts.withLock { $0 } == 1)
    }
  }
}

private func savedSession() -> TestStoredSession {
  TestStoredSession(
    displayName: "Saved", baseUrl: "https://example.com", username: "reader",
    accessToken: "old-token", apiKey: "key")
}

private struct SaveFailure: Error {}
private final class FailingSessionStore: SourceSessionStore {
  let sessionFlow = CurrentValueFlow<TestStoredSession?>(nil)
  let attempts = Mutex(0)
  let cancellation: Bool
  init(cancellation: Bool) { self.cancellation = cancellation }
  func save(session: TestStoredSession) async throws {
    attempts.withLock { $0 += 1 }
    if cancellation { throw CancellationError() }
    throw SaveFailure()
  }
  func clear() async throws { sessionFlow.set(nil) }
}
