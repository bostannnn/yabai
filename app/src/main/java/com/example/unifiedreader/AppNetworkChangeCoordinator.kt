package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import javax.inject.Inject
import kotlinx.coroutines.flow.first

class StoredSessionServerAddressPreference @Inject constructor(
    private val preferences: Map<SourceType, @JvmSuppressWildcards RemoteServerAddressPreference>,
) : RemoteServerAddressPreference {
    override suspend fun preferPrimaryAddresses() {
        SourceType.entries.forEach { preferences[it]?.preferPrimaryAddresses() }
    }
}

/** Acts on the device getting onto a network anew (see [isNewConnectionAfter]). */
class AppNetworkChangeCoordinator(
    private val networkConnectivityMonitor: AppNetworkConnectivityMonitor,
    private val serverAddressPreference: RemoteServerAddressPreference,
) {
    // Takes the stored-session preference directly, so no module binding is needed.
    @Inject constructor(
        networkConnectivityMonitor: AppNetworkConnectivityMonitor,
        serverAddressPreference: StoredSessionServerAddressPreference,
    ) : this(networkConnectivityMonitor, serverAddressPreference as RemoteServerAddressPreference)

    suspend fun isNetworkAvailable(): Boolean = networkConnectivityMonitor.networkStateFlow.first().isAvailable

    /**
     * Runs [onNewConnection] for each new connection, after pointing every source back at its primary
     * address: the new network decides which address answers, and the failover falls back again when
     * the primary doesn't.
     */
    suspend fun observeNewConnections(onNewConnection: suspend () -> Unit) {
        var previous: AppNetworkState? = null
        networkConnectivityMonitor.networkStateFlow.collect { state ->
            val isNewConnection = state.isNewConnectionAfter(previous)
            previous = state
            if (!isNewConnection) return@collect
            serverAddressPreference.preferPrimaryAddresses()
            onNewConnection()
        }
    }
}
