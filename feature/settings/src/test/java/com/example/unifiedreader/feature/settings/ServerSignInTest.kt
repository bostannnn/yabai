package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibrarySyncState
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
    fun onlyComicsOfferSingleIssues() {
        val row = ReadingDefaultsRow("1", "Sample library", null, null)
        assertEquals("Single books", row.groupingLabel(false))
        assertEquals("Single issues", row.copy(comics = true).groupingLabel(false))
        assertEquals("Series", row.copy(comics = true).groupingLabel(true))
    }

    @Test
    fun keyNeedsOnlyAnAddressAndANonBlankSecret() {
        val secret = UUID.randomUUID().toString()
        val filled = form.copy(password = secret)
        assertEquals(ServerSignIn.Key, source.signIn)
        assertEquals("API key", source.signIn.secretLabel)
        assertEquals(
            "In BookOrbit, go to Settings › You › API keys. Choose Read and write. " +
                "For a regular key, select your libraries and tick Download books.",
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
        assertNull(serverAccountLine(filled))
        listOf(SourceType.KAVITA, SourceType.GRIMMORY).forEach {
            assertEquals(ServerSignIn.Account, it.signIn)
            assertFalse(filled.copy(source = it, displayName = it.profile.displayName).canSubmit)
        }
    }

    @Test
    fun hubShowsTheDownloadWarningAheadOfTheSyncTime() {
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
            libraries = ServerLibraryActions({}, {}, {}),
        )
        val connected = form.copy(hasStoredSession = true, availableLibraries = listOf(Library("a", source, "A")))
        val entry = SourceSettingsEntry(source, connected, actions)
        assertTrue(entry.canChooseLibraries)
        assertTrue(entry.copy(connection = connected.copy(availableLibraries = emptyList())).canChooseLibraries)
        assertFalse(entry.copy(actions = actions.copy(libraries = null)).canChooseLibraries)
        assertFalse(entry.copy(connection = form).canChooseLibraries)
        assertFalse(entry.copy(sourceType = SourceType.GRIMMORY).canChooseLibraries)
    }

    @Test
    fun libraryCountUsesOnlyIdsStillOfferedAndTheLeadDescribesTheServer() {
        val offered = listOf("a", "b", "c").map { Library(it, source, it) }
        val state = form.copy(availableLibraries = offered)
        val choice = LibrarySyncState(setOf("a", "b", "c"), confirmed = true)
        assertEquals("All 3 libraries", state.copy(librarySync = choice).libraryChoiceLine())
        val partial = choice.copy(ids = setOf("b", "c", "old"))
        assertEquals("2 of 3 libraries", state.copy(librarySync = partial).libraryChoiceLine())
        assertEquals("Getting your books from BookOrbit.", source.profile.firstSyncLead)
        assertNull(state.copy(librarySync = choice).lastSyncOr(10L))
    }

    @Test
    fun accountsKeepTheOriginalFailureHint() {
        listOf(SourceType.KAVITA, SourceType.GRIMMORY).forEach {
            assertEquals("Check your server address and credentials, then try again.", it.signIn.failureHint)
        }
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
