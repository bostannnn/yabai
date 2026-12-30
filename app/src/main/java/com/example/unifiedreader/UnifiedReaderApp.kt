package com.example.unifiedreader

import android.app.Application
import coil.ImageLoader
import coil.ImageLoaderFactory
import com.example.unifiedreader.feature.settings.loadStartupSettingsPreferences
import com.example.unifiedreader.ui.theme.applyAndroidThemeMode
import dagger.hilt.android.HiltAndroidApp
import javax.inject.Inject

@HiltAndroidApp
class UnifiedReaderApp : Application(), ImageLoaderFactory {
    @Inject lateinit var highlights: BookOrbitHighlightStartup
    @Inject lateinit var thumbnailRepair: CoverRepairInterceptor

    override fun newImageLoader(): ImageLoader = ImageLoader.Builder(this)
        .components { add(thumbnailRepair) }
        .build()

    override fun onCreate() {
        super.onCreate()
        highlights.claimAtStartup()
        val themeMode = loadStartupSettingsPreferences(this).themeMode
        applyAndroidThemeMode(themeMode)
    }
}
