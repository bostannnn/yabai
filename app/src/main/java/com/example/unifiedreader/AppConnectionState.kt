package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState

/** Missing entries use the same defaults as a fresh app state, including for Local. */
internal fun AppUiState.connection(source: SourceType): RemoteSourceConnectionUiState =
    connections[source] ?: RemoteSourceConnectionUiState(source)

/** Replaces just one server's state. Local has no stored connection entry. */
internal fun AppUiState.withConnection(
    source: SourceType,
    connection: RemoteSourceConnectionUiState,
): AppUiState = if (source == SourceType.LOCAL) this else copy(connections = connections + (source to connection))

/** Stable server order for UI lists and first-match logic, independent of map insertion order. */
internal fun AppUiState.orderedRemoteConnections(): List<RemoteSourceConnectionUiState> =
    SourceType.entries.filter { it != SourceType.LOCAL }.map { connection(it) }

internal fun AppUiState.isAnySourceSyncing(): Boolean =
    connections.values.any(RemoteSourceConnectionUiState::isConnecting)
