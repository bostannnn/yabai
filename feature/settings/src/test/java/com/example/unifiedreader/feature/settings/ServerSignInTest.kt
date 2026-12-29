package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.ui.components.AppStatusTone
import java.util.UUID
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ServerSignInTest {
    private val source = SourceType.BOOKORBIT
    private val form = RemoteSourceConnectionUiState(source, displayName = "", baseUrl = source.profile.serverUrlExample)

    @Test
    fun keyNeedsOnlyAnAddressAndANonBlankSecret() {
        val secret = UUID.randomUUID().toString()
        val filled = form.copy(password = secret)
        assertEquals(ServerSignIn.Key, source.signIn)
        assertEquals("API key", source.signIn.secretLabel)
        assertEquals(
            "Create it in BookOrbit under Settings, API keys. Tick Read and write, your libraries and Download books.",
            source.signIn.help,
        )
        val pasted = "  $secret\n"
        assertTrue(source.signIn.input(pasted) == secret)
        assertTrue(ServerSignIn.Account.input(pasted) == pasted)
        assertTrue(filled.toFormState().canConnect)
        assertFalse(filled.toFormState().toString().contains(secret))
        assertFalse(filled.copy(baseUrl = " ").canSubmit)
        assertFalse(filled.copy(isConnecting = true).canSubmit)
        assertFalse(form.copy(password = "  ").canSubmit)
        assertTrue(form.copy(hasStoredSession = true).canSubmit)
        assertFalse(form.copy(hasStoredSession = true, isRemoving = true).canSubmit)
        assertNull(serverAccountLine(filled))
        listOf(SourceType.KAVITA, SourceType.GRIMMORY).forEach {
            assertEquals(ServerSignIn.Account, it.signIn)
            assertFalse(filled.copy(source = it, displayName = it.profile.displayName).canSubmit)
        }
    }

    @Test
    fun missingDownloadPermissionStaysVisibleAfterSuccessfulSync() {
        val limited = form.copy(hasStoredSession = true, downloadWarning = "Warning")
        val status = remoteSourceHubStatus(limited, SourceConnectivityState.Online, lastSyncedAtEpochMillis = 1L)
        assertEquals(SourceHubStatus("“Download books” is off", AppStatusTone.Problem), status)
        val restored = limited.copy(downloadWarning = null)
        assertEquals(AppStatusTone.Good, remoteSourceHubStatus(restored, SourceConnectivityState.Online, null).tone)
    }

    @Test
    fun onlyAListedSourceWithSyncSupportOffersTheChoice() {
        val actions = RemoteSourceSettingsActions(
            {}, {}, {}, {}, {}, {}, {}, null, {}, {}, {}, {},
            libraries = ServerLibraryActions({ emptySet() }, {}, {}),
        )
        val connected = form.copy(hasStoredSession = true, availableLibraries = listOf(Library("a", source, "A")))
        val entry = SourceSettingsEntry(source, connected, actions)
        assertTrue(entry.canChooseLibraries)
        assertFalse(entry.copy(actions = actions.copy(libraries = null)).canChooseLibraries)
        assertFalse(entry.copy(connection = form).canChooseLibraries)
        assertFalse(entry.copy(sourceType = SourceType.GRIMMORY).canChooseLibraries)
    }

    @Test
    fun newerVersionLineNeedsAStoredServer() {
        assertNull(form.copy(newerThanTested = true).versionLine)
        assertNull(form.copy(hasStoredSession = true).versionLine)
        assertEquals(
            "This BookOrbit is newer than yabai knows. If something stops working, update yabai.",
            form.copy(hasStoredSession = true, newerThanTested = true).versionLine,
        )
    }

    @Test
    fun firstChoiceIncludesAllAndSubsequentChoicesOnlyIncludeSavedLibrariesStillOffered() {
        val libraries = listOf(Library("a", source, "A"), Library("b", source, "B"))
        assertEquals(setOf("a", "b"), selectedLibraryIds(libraries, emptySet()))
        assertEquals(setOf("b"), selectedLibraryIds(libraries, setOf("b", "c")))
        assertTrue(selectedLibraryIds(libraries, setOf("c")).isEmpty())
    }
}
