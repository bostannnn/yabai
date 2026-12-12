import DataKavita

extension KavitaSession {
  func toStoredSession(
    displayName: String, baseUrl: String, backupBaseUrl: String?, activeBaseUrl: String?,
    username: String
  ) -> KavitaStoredSession {
    KavitaStoredSession(
      displayName: displayName, baseUrl: baseUrl, backupBaseUrl: backupBaseUrl,
      activeBaseUrl: activeBaseUrl, username: username, accessToken: accessToken,
      refreshToken: refreshToken, apiKey: apiKey)
  }
}
