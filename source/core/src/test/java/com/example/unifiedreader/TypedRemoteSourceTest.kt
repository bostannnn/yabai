package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.fail
import org.junit.Test

class TypedRemoteSourceTest {
    @Test
    fun `prepared operation retains its typed request and session after another preparation`() = runTest {
        val source = TestSource()
        val first = source.prepareConnect(Connection) as RemoteSourcePreparation.Ready
        val original = source.preparation
        source.preparation = original.copy(request = TestRequest("https://other.example", "other-reader"))
        val second = source.prepareRefresh(Connection) as RemoteSourcePreparation.Ready

        source.executeConnect(first)
        assertSame(original, source.executed)
        assertSame(original.request, first.request)
        assertSame(original.fallbackSession, source.executed?.fallbackSession)
        source.executeConnect(second)
        assertSame(source.preparation, source.executed)
    }

    @Test
    fun `sync forwards action callbacks and progress to the typed implementation`() = runTest {
        val source = TestSource()
        val ready = source.prepareRefresh(Connection) as RemoteSourcePreparation.Ready
        var coverClears = 0
        val progress = mutableListOf<SourceSyncProgress>()
        val result = source.executeSync(
            ready,
            ServerConnectionAction.FastSync,
            clearCoverState = { coverClears += 1 },
            onProgress = { progress += it },
        )

        assertSame(source.preparation, source.executed)
        assertEquals(ServerConnectionAction.FastSync, source.action)
        assertEquals(1, coverClears)
        assertEquals(listOf(source.syncStartProgress), progress)
        assertSame(source.syncResult, result)
    }

    @Test
    fun `prepared execution propagates cancellation`() = runTest {
        val source = TestSource()
        val cancellation = CancellationException("cancel sync")
        source.failure = cancellation
        val ready = source.prepareConnect(Connection) as RemoteSourcePreparation.Ready
        try {
            source.executeConnect(ready)
            fail("Cancellation must propagate")
        } catch (caught: CancellationException) {
            assertSame(cancellation, caught)
        }
    }
}

private val Connection = RemoteSourceConnectionUiState(SourceType.KAVITA)

private data class TestRequest(override val baseUrl: String, override val username: String) : SourceSyncRequest

private object TestSession : StoredSourceSession {
    override val sourceType = SourceType.KAVITA
    override val displayName = "Test source"
    override val baseUrl = "https://example.test"
    override val backupBaseUrl: String? = null
    override val activeBaseUrl: String? = null
    override val username = "reader"
}

private class TestSource : TypedRemoteSource<TestRequest, TestSession>() {
    override val sourceType = SourceType.KAVITA
    override val capabilities = emptySet<SourceCapability>()
    override val sessionFlow = MutableStateFlow<TestSession?>(TestSession)
    override val syncStartProgress = SourceSyncProgress("Syncing", 0f)
    var preparation = SourceSyncPreparation.Ready(
        request = TestRequest(TestSession.baseUrl, TestSession.username),
        activeConnection = Connection,
        fallbackSession = TestSession,
        successConnectionMessage = "Connected",
        failurePrefix = "Failed",
    )
    var executed: SourceSyncPreparation.Ready<TestRequest, TestSession>? = null
    var action: ServerConnectionAction? = null
    var failure: CancellationException? = null
    val syncResult = SourceSyncExecutionResult.Success(0, 0, emptyMap(), connection = Connection)

    override fun prepareConnectRequest(connection: RemoteSourceConnectionUiState) = preparation
    override fun prepareRefreshRequest(connection: RemoteSourceConnectionUiState) = preparation
    override fun refreshedConnectionState(connection: RemoteSourceConnectionUiState) = connection

    override suspend fun executeConnectRequest(
        preparation: SourceSyncPreparation.Ready<TestRequest, TestSession>,
    ): SourceConnectExecutionResult {
        failure?.let { throw it }
        executed = preparation
        return SourceConnectExecutionResult.Success(0, connection = preparation.activeConnection)
    }

    override suspend fun executeSyncRequest(
        preparation: SourceSyncPreparation.Ready<TestRequest, TestSession>,
        action: ServerConnectionAction,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ): SourceSyncExecutionResult {
        executed = preparation
        this.action = action
        clearCoverState()
        onProgress(syncStartProgress)
        return syncResult
    }
}
