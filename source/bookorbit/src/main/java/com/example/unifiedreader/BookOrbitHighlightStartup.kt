package com.example.unifiedreader

import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.data.repository.JournalUploadLocks
import javax.inject.Inject
import javax.inject.Provider
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private const val STARTED = "bookorbit-highlights-started-39"

class BookOrbitHighlightStartup @Inject constructor(
    private val source: Provider<BookOrbitListEdits>,
    private val locks: JournalUploadLocks,
    @ApplicationScope private val scope: CoroutineScope,
) {
    // Reserve the sign-in lock immediately. Read the one saved BookOrbit slot and migrate on IO.
    fun claimAtStartup() {
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            locks.withLock(orbitSource) {
                withContext(Dispatchers.IO) { claimOnce(source.get()) }
            }
        }
    }

    private fun claimOnce(edits: BookOrbitListEdits) {
        edits.database.runInTransaction(Runnable {
            if (edits.settings.settingValue(STARTED) != null) return@Runnable
            edits.queue.session?.let { startup ->
                edits.database.annotationDao().claim(orbitSource.name, startup.listOwner)
            }
            // A later sign-in must wait for confirmed selection, even across a restart.
            edits.settings.upsertSetting(ListSettingEntity(STARTED, "1"))
        })
    }
}
