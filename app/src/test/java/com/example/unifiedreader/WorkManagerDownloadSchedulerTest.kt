package com.example.unifiedreader

import android.app.Application
import android.content.res.Resources
import androidx.test.core.app.ApplicationProvider
import androidx.work.Configuration
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkInfo
import androidx.work.WorkManager
import androidx.work.await
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadEntry
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus
import com.example.unifiedreader.feature.downloads.RemoteDownloadQueueController
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = WorkManagerDownloadSchedulerTest.TestApplication::class)
class WorkManagerDownloadSchedulerTest {
    // The local JVM suite omits merged Android resources. Use WorkManager's in-memory database.
    class TestApplication : Application() {
        private val testResources by lazy {
            val base = super.getResources()
            @Suppress("DEPRECATION")
            object : Resources(base.assets, base.displayMetrics, base.configuration) {
                override fun getBoolean(id: Int): Boolean =
                    if (id == androidx.work.R.bool.workmanager_test_configuration) true else base.getBoolean(id)
            }
        }

        override fun getResources(): Resources = testResources
    }

    @Test
    fun ordinarySchedulingKeepsExistingWorkButExplicitRetryGetsAFreshRequest() = runBlocking {
        val context = ApplicationProvider.getApplicationContext<Application>()
        WorkManager.initialize(context, Configuration.Builder().build())
        val manager = WorkManager.getInstance(context)
        val entry = DownloadEntry(
            id = "test-entry", selectedItemId = "book", selectedItemTitle = "Book",
            sourceType = SourceType.KAVITA, actionItems = emptyList(), trackedItemIds = setOf("book"),
            completedItemIds = emptySet(), status = DownloadEntryStatus.Queued,
            createdAtEpochMillis = 1, updatedAtEpochMillis = 1,
        )
        val store = TestDownloadQueueStore(listOf(entry))
        val queue = RemoteDownloadQueueController(store, WorkManagerDownloadScheduler(manager), emptyList())
        val name = "remote-download-entry-${entry.id}"
        val previous = OneTimeWorkRequestBuilder<RemoteDownloadWorker>()
            .setInitialDelay(1, TimeUnit.DAYS)
            .build()
        fun currentId() = manager.getWorkInfosForUniqueWork(name).get(5, TimeUnit.SECONDS).single { !it.state.isFinished }.id
        withTimeout(10_000) {
            try {
                manager.enqueueUniqueWork(name, ExistingWorkPolicy.KEEP, previous).await()
                queue.ensureScheduled()
                assertEquals(previous.id, currentId())
                // Simulate a worker still finishing a file. Reconnection must leave a successor
                // waiting on that same work, even if the worker has already decided to exit.
                store.updateStatus(entry.id, DownloadEntryStatus.Running)
                queue.ensureScheduled { false }
                assertEquals(DownloadEntryStatus.PausedConnectivity, store.getEntry(entry.id)?.status)
                queue.ensureScheduled { true }
                val work = manager.getWorkInfosForUniqueWork(name).get(5, TimeUnit.SECONDS)
                assertEquals(previous.id, work.single { it.state == WorkInfo.State.ENQUEUED }.id)
                assertEquals(1, work.count { it.state == WorkInfo.State.BLOCKED })
                // Room records failure before the old worker has returned its result to WorkManager.
                store.updateStatus(entry.id, DownloadEntryStatus.Failed)
                queue.retry(entry.id)
                val retryId = currentId()
                assertNotEquals(previous.id, retryId)
                queue.retry(entry.id)
                queue.ensureScheduled()
                assertEquals(retryId, currentId())
            } finally {
                manager.cancelUniqueWork(name).await()
            }
        }
    }
}
