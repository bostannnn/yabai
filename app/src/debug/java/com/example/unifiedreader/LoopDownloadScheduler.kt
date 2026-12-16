package com.example.unifiedreader

import com.example.unifiedreader.feature.downloads.DownloadWorkScheduler
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import java.util.concurrent.atomic.AtomicReference

/** An instrumentation test can hold one interruption after the real queue has saved Canceling. */
@Module
@InstallIn(SingletonComponent::class)
object LoopDownloadScheduler {
    val holdStop = AtomicReference<((() -> Unit) -> Unit)?>(null)

    @Provides
    fun decorator(): DownloadSchedulerDecorator = DownloadSchedulerDecorator { scheduler ->
        object : DownloadWorkScheduler by scheduler {
            override fun cancelEntry(entryId: String) {
                val hold = holdStop.get()
                if (hold == null) scheduler.cancelEntry(entryId) else hold { scheduler.cancelEntry(entryId) }
            }
        }
    }
}
