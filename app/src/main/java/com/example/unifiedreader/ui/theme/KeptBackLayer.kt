package com.example.unifiedreader.ui.theme

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.edit
import com.example.unifiedreader.ui.components.AppBackLayer
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.components.rememberAppBackLayer
import kotlinx.coroutines.flow.drop

/** The colour under the screens. It is remembered between launches: the app may open on Settings, where no book lends one. */
@Composable
internal fun rememberKeptBackLayer(): AppBackLayer {
    val context = LocalContext.current.applicationContext
    val preferences = remember(context) { context.getSharedPreferences(BackLayerPreferences, Context.MODE_PRIVATE) }
    val layer = rememberAppBackLayer(remember(preferences) { preferences.tones() ?: loopCoverTones(null) })
    LaunchedEffect(layer, preferences) { snapshotFlow { layer.kept }.drop(1).collect(preferences::keep) }
    return layer
}

internal fun SharedPreferences.keep(tones: LoopCoverTones) = edit {
    putInt(DeepKey, tones.deep.toArgb())
    putInt(GlowKey, tones.glow.toArgb())
    putInt(NightKey, tones.night.toArgb())
}

internal fun SharedPreferences.tones(): LoopCoverTones? =
    if (!contains(NightKey)) null else LoopCoverTones(Color(getInt(DeepKey, 0)), Color(getInt(GlowKey, 0)), Color(getInt(NightKey, 0)))

private const val BackLayerPreferences = "app_back_layer"
private const val DeepKey = "deep"
private const val GlowKey = "glow"
private const val NightKey = "night"
