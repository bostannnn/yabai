package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.network.isRemoteAuthorizationFailure
import com.example.unifiedreader.feature.reader.core.DownloadDeniedException
import com.example.unifiedreader.feature.reader.core.ReaderOpenFailure
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode

/** Kept only for the current request. The active reader and the library remain untouched. */
data class ReaderOpenRequest(
    val item: ReadableItem,
    val retainedItem: ReadableItem?,
    val openMode: ReaderOpenMode,
    val skipProgressSync: Boolean,
)

data class ReaderOpenIssue(
    val request: ReaderOpenRequest,
    val failure: ReaderOpenFailure,
    val syncNoticeId: Long? = null,
    val retrying: Boolean = false,
)

internal fun Throwable.readerOpenFailure(source: SourceType): ReaderOpenFailure = when {
    this is DownloadDeniedException -> ReaderOpenFailure.DownloadDenied(explanation)
    isRemoteAuthorizationFailure() -> ReaderOpenFailure.ServerNotConnected(source)
    this is RemoteSourceUnavailableException || isRemoteServerAddressRetryableFailure() ->
        ReaderOpenFailure.ServerUnreachable(source)
    else -> ReaderOpenFailure.Unknown
}

internal fun RemoteSourceConnectivityProbeResult.openFailure(source: SourceType): ReaderOpenFailure? = when (this) {
    RemoteSourceConnectivityProbeResult.NotConfigured -> ReaderOpenFailure.ServerNotConnected(source)
    is RemoteSourceConnectivityProbeResult.Offline -> ReaderOpenFailure.ServerUnreachable(source)
    is RemoteSourceConnectivityProbeResult.Failed -> throwable.readerOpenFailure(source)
    RemoteSourceConnectivityProbeResult.NoHealthCheck,
    RemoteSourceConnectivityProbeResult.Online -> null
}
