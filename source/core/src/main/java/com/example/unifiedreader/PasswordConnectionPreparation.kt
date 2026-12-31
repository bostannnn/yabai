package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState

/** Prepares password sign-in and saved-session refresh without saving or starting a request. */
class PasswordConnectionPreparation<Request : SourceSyncRequest, Session : StoredSourceSession>(
    source: SourceType,
    private val matchingStoredSession: (String, String?, String) -> Session?,
    private val createRequest: (RemoteConnectionInput<out Session>) -> Request,
    private val copyFallback: (Session, RemoteConnectionInput<out Session>) -> Session,
    private val validateStoredSession: (Session) -> String? = { null },
) {
    private val name = source.displayName()

    fun refreshedConnectionState(connection: RemoteSourceConnectionUiState): RemoteSourceConnectionUiState =
        refreshedRemoteConnectionState(
            connection = connection,
            baseUrl = connection.baseUrl,
            backupBaseUrl = connection.backupBaseUrl,
            username = connection.username,
            copyHasStoredSession = { form, stored -> form.copy(hasStoredSession = stored) },
            matchingStoredSession = matchingStoredSession,
        )

    fun prepareConnect(connection: RemoteSourceConnectionUiState): SourceSyncPreparation<Request, Session> {
        val result = prepareRemoteConnectInput(
            connection = connection,
            displayName = connection.displayName,
            baseUrl = connection.baseUrl,
            backupBaseUrl = connection.backupBaseUrl,
            username = connection.username,
            password = connection.password,
            invalidConnection = { message -> invalidConnection(connection, message) },
            matchingStoredSession = matchingStoredSession,
            missingRequiredFieldsMessage = "Fill in the $name server name and username.",
            missingCredentialMessage = "Enter the $name password or use the saved server details.",
            validateSavedSession = { saved, _ -> saved?.let(validateStoredSession) },
        )
        return when (result) {
            is RemoteConnectionInputPreparation.Invalid -> SourceSyncPreparation.Invalid(result.connection)
            is RemoteConnectionInputPreparation.Ready -> {
                val input = result.input
                SourceSyncPreparation.Ready(
                    request = createRequest(input),
                    activeConnection = connection.copy(
                        baseUrl = input.baseUrl,
                        backupBaseUrl = input.backupBaseUrl.orEmpty(),
                    ),
                    fallbackSession = input.savedSession?.let { copyFallback(it, input) },
                    successConnectionMessage = connectionSuccessMessage(
                        "Connected to $name. Tap Sync now to get your library.",
                        input.cleartextWarningMessage,
                    ),
                    failurePrefix = "Unable to connect to $name",
                )
            }
        }
    }

    fun prepareRefresh(
        connection: RemoteSourceConnectionUiState,
        storedSession: Session?,
    ): SourceSyncPreparation<Request, Session> {
        val result = prepareRemoteRefreshInput(
            connection = connection,
            storedSession = storedSession,
            restoreConnection = { form, session -> form.withStoredSession(session) },
            refreshedConnectionState = ::refreshedConnectionState,
            invalidConnection = ::invalidConnection,
            validateStoredSession = validateStoredSession,
        )
        return when (result) {
            StoredSessionRefreshInputPreparation.MissingSession -> SourceSyncPreparation.MissingSession
            is StoredSessionRefreshInputPreparation.Invalid -> SourceSyncPreparation.Invalid(result.connection)
            is StoredSessionRefreshInputPreparation.Ready -> SourceSyncPreparation.Ready(
                request = createRequest(result.asConnectionInput()),
                activeConnection = result.connection,
                fallbackSession = result.session,
                successConnectionMessage = connectionSuccessMessage("$name library synced.", result.cleartextWarningMessage),
                failurePrefix = "Unable to sync $name",
            )
        }
    }

    private fun invalidConnection(connection: RemoteSourceConnectionUiState, message: String) =
        connection.copy(message = message, isError = true)
}
