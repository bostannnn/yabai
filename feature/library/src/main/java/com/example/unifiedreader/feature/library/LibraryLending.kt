package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import kotlin.reflect.KMutableProperty0

/**
 * What a page lends the app's bars while it is the one on screen. While the library changes two pages are there. The leaving one
 * takes back only what is still its own, and one that comes back, because the change was turned round on its way, takes its place again.
 */
@Composable
internal fun <T : Any> LendWhileShown(slot: KMutableProperty0<T?>, value: T) {
    val leaving = LocalAppScreenLeaving.current
    SideEffect { if (!leaving && slot.get() !== value) slot.set(value) }
    DisposableEffect(slot, value) {
        onDispose { if (slot.get() === value) slot.set(null) }
    }
}
