package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import javax.inject.Inject

class GrimmoryRemoteSourceHealthCheck @Inject constructor(
    private val grimmoryApiFactory: GrimmoryApiFactory,
    private val grimmoryCredentialStore: GrimmoryCredentialStore,
) : RemoteSourceHealthCheck {
    override val sourceType: SourceType = SourceType.GRIMMORY

    override suspend fun check(): RemoteSourceHealthCheckResult {
        val session = grimmoryCredentialStore.sessionFlow.value ?: return RemoteSourceHealthCheckResult.NotConfigured
        runWithStoredSessionAddressFailover(
            sessionStore = grimmoryCredentialStore,
            session = session,
            createApi = grimmoryApiFactory::create,
        ) { api, activeSession ->
            val refreshedSession = api.refreshSession(activeSession.refreshToken)
            grimmoryCredentialStore.save(
                activeSession.copy(
                    accessToken = refreshedSession.accessToken,
                    refreshToken = refreshedSession.refreshToken,
                ),
            )
        }
        return RemoteSourceHealthCheckResult.Online
    }
}
