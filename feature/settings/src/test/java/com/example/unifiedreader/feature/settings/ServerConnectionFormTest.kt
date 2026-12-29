package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ServerConnectionFormTest {
    @Test
    fun `a new server's addresses start empty`() {
        listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT).forEach { source ->
            val connection = RemoteSourceConnectionUiState(source)
            assertEquals("", connection.baseUrl)
            assertEquals("", connection.backupBaseUrl)
        }
    }

    @Test
    fun `a server that does not answer is said plainly and keeps its error for Details`() {
        val raw = "Sync failed: Failed to connect to localhost/127.0.0.1:8820"
        assertEquals(
            ServerProblem("Can't reach Grimmory. Showing what's on this device.", raw),
            serverProblem(SourceType.GRIMMORY, raw, signedIn = true),
        )
        assertEquals(
            ServerProblem("Can't reach Kavita. Check the address, and that the server is on.", raw),
            serverProblem(SourceType.KAVITA, raw, signedIn = false),
        )
        assertEquals(ServerProblem("Wrong password"), serverProblem(SourceType.KAVITA, "Wrong password", signedIn = false))
        assertEquals(
            ServerProblem("Can't reach Kavita. Uploads wait here until it answers.", raw),
            uploadProblem(SourceType.KAVITA, raw),
        )
        assertEquals(ServerProblem(raw), uploadProblem(source = null, raw))
        val dropped = "unexpected end of stream on http://localhost:5000/..."
        assertEquals(
            ServerProblem("Can't reach Kavita. Uploads wait here until it answers.", dropped),
            uploadProblem(SourceType.KAVITA, dropped),
        )
    }

    @Test
    fun `a server's own fault is said plainly too`() {
        val raw = "Unable to sync Kavita: Kavita request failed (503 Service Unavailable)."
        assertEquals(
            ServerProblem("Kavita isn't working right now. Showing what's on this device.", raw),
            serverProblem(SourceType.KAVITA, raw, signedIn = true),
        )
        val refused = "Kavita request failed (400 Bad Request): 512 is not a page"
        assertEquals(ServerProblem(refused), serverProblem(SourceType.KAVITA, refused, signedIn = true))
    }

    @Test
    fun `sync button stays hidden until a stored session exists`() {
        val actionState = buildServerConnectionActionState(
            state = formState(hasStoredSession = false, isConnecting = false),
        )

        assertFalse(actionState.showSyncButton)
        assertNull(actionState.activeAction)
        assertFalse(actionState.canSync)
    }

    @Test
    fun `stored session connect uses explicit connect action`() {
        val actionState = buildServerConnectionActionState(
            state = formState(
                hasStoredSession = true,
                isConnecting = true,
                activeAction = ServerConnectionAction.Connect,
            ),
        )

        assertTrue(actionState.showSyncButton)
        assertEquals(ServerConnectionAction.Connect, actionState.activeAction)
        assertFalse(actionState.canSync)
    }

    @Test
    fun `sync button spinner only appears during explicit sync`() {
        val actionState = buildServerConnectionActionState(
            state = formState(
                hasStoredSession = true,
                isConnecting = true,
                activeAction = ServerConnectionAction.Sync,
            ),
        )

        assertEquals(ServerConnectionAction.Sync, actionState.activeAction)
        assertFalse(actionState.canSync)
    }

    @Test
    fun `full sync button spinner only appears during explicit full sync`() {
        val actionState = buildServerConnectionActionState(
            state = formState(
                hasStoredSession = true,
                isConnecting = true,
                activeAction = ServerConnectionAction.FullSync,
            ),
        )

        assertEquals(ServerConnectionAction.FullSync, actionState.activeAction)
        assertFalse(actionState.canSync)
    }

    @Test
    fun `stored session can sync when idle`() {
        val actionState = buildServerConnectionActionState(
            state = formState(
                hasStoredSession = true,
                isConnecting = false,
            ),
        )

        assertTrue(actionState.canSync)
    }
}

private fun formState(
    hasStoredSession: Boolean,
    isConnecting: Boolean,
    activeAction: ServerConnectionAction? = null,
    password: String = "",
): ServerConnectionFormState = ServerConnectionFormState(
    displayName = "Server",
    baseUrl = "https://server.example",
    backupBaseUrl = "",
    username = "user",
    password = password,
    hasStoredSession = hasStoredSession,
    isConnecting = isConnecting,
    activeAction = activeAction,
    syncProgressFraction = null,
    syncProgressLabel = null,
    message = null,
    isError = false,
    sourceType = SourceType.KAVITA,
    canConnect = true,
)
