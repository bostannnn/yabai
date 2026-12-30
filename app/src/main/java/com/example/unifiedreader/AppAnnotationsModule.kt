package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.feature.annotations.AnnotationStore
import com.example.unifiedreader.feature.annotations.RoomAnnotationStore
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object AppAnnotationsModule {
    @Provides
    @Singleton
    fun provideAnnotationStore(
        database: UnifiedReaderDatabase, dispatchers: AppDispatchers, sync: BookOrbitHighlights,
    ): AnnotationStore =
        RoomAnnotationStore(database.annotationDao(), io = dispatchers.io, sync = sync, database = database)
}
