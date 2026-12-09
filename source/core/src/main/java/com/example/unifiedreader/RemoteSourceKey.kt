package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import dagger.MapKey

@MapKey
@Target(AnnotationTarget.FUNCTION)
@Retention(AnnotationRetention.RUNTIME)
annotation class RemoteSourceKey(val value: SourceType)
