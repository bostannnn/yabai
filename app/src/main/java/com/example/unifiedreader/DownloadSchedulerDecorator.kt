package com.example.unifiedreader

import com.example.unifiedreader.feature.downloads.DownloadWorkScheduler
import dagger.BindsOptionalOf
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent

fun interface DownloadSchedulerDecorator {
    fun decorate(scheduler: DownloadWorkScheduler): DownloadWorkScheduler
}

@Module
@InstallIn(SingletonComponent::class)
interface DownloadSchedulerBindings {
    @BindsOptionalOf
    fun decorator(): DownloadSchedulerDecorator
}
