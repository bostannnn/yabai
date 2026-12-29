package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class StoredServerNoticesTest {
    private val stored = object : VersionedSourceSession {
        override val sourceType = SourceType.BOOKORBIT
        override val displayName = sourceType.profile.displayName
        override val baseUrl = sourceType.profile.serverUrlExample
        override val activeBaseUrl = baseUrl
        override val backupBaseUrl = SourceType.KAVITA.profile.serverUrlExample
        override val username = ""
        override val newerThanTested = true
        override val downloadWarning = "Warning"
    }

    @Test
    fun onlyTheSameServerAndBothAddressesKeepTheSavedFlagAndNotices() {
        val form = RemoteSourceConnectionUiState(stored.sourceType).withStoredSession(stored)
        val current = form.copy(username = "ignored").withCurrentStoredFlag(stored)
        assertTrue(current.hasStoredSession && current.canSubmit)
        assertTrue(current.newerThanTested && current.downloadWarning == stored.downloadWarning)
        listOf(
            current.copy(source = SourceType.GRIMMORY).withCurrentStoredFlag(stored),
            current.copy(baseUrl = stored.backupBaseUrl).withCurrentStoredFlag(stored),
            current.copy(backupBaseUrl = "").withCurrentStoredFlag(stored),
            current.withCurrentStoredFlag(null),
            current.withStoredSession(null),
        ).forEach {
            assertFalse(it.hasStoredSession)
            assertFalse(it.canSubmit)
            assertFalse(it.newerThanTested)
            assertNull(it.downloadWarning)
        }
    }
}
