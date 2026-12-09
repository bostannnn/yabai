package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import dagger.multibindings.IntoMap

@Module
@InstallIn(SingletonComponent::class)
abstract class RemoteSourcesModule {
    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.KAVITA)
    abstract fun kavita(source: AppKavitaRemoteSource): RemoteSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.STUMP)
    abstract fun stump(source: AppStumpRemoteSource): RemoteSource

    @Binds
    @IntoMap
    @RemoteSourceKey(SourceType.GRIMMORY)
    abstract fun grimmory(source: AppGrimmoryRemoteSource): RemoteSource
}
