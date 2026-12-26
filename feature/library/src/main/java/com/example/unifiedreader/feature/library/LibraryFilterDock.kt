package com.example.unifiedreader.feature.library

import android.content.Context
import android.view.accessibility.AccessibilityManager
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.datastore.preferences.core.edit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

// A modal sheet gives touch exploration its own window. In the inline dock,
// TalkBack otherwise continues from Filters to Sort and the books behind it.
@Composable
internal fun touchExplorationEnabled(): Boolean {
    val context = LocalContext.current
    val manager = remember(context) { context.getSystemService(AccessibilityManager::class.java) }
    var exploring by remember(manager) { mutableStateOf(manager?.isTouchExplorationEnabled == true) }
    DisposableEffect(manager) {
        val listener = AccessibilityManager.TouchExplorationStateChangeListener { exploring = it }
        manager?.addTouchExplorationStateChangeListener(listener)
        exploring = manager?.isTouchExplorationEnabled == true
        onDispose { manager?.removeTouchExplorationStateChangeListener(listener) }
    }
    return exploring
}

/**
 * Whether the filters are docked open beside the library on an Expanded window. The Filters chip
 * shows and hides them, and the app remembers which across launches. [openRequest] counts the times
 * something asked for a section, so a panel that is open already turns to it.
 */
@Stable
internal class LibraryFilterDockState(private val context: Context) {
    var open by mutableStateOf(false)
        private set
    var openRequest by mutableIntStateOf(0)
        private set

    /** True once the saved state is read: a panel restored then appears in place instead of sliding in. */
    var loaded by mutableStateOf(false)
        private set
    private var changed = false

    suspend fun load() {
        val saved = withContext(Dispatchers.IO) { preferences().getBoolean(OpenKey, false) }
        if (!changed) open = saved
        loaded = true
    }

    /** Shows the panel, turned to the section asked for (if any). */
    fun show() {
        openRequest++
        set(true)
    }

    fun hide() = set(false)

    private fun set(value: Boolean) {
        changed = true
        if (open == value) return
        open = value
        preferences().edit().putBoolean(OpenKey, value).apply()
    }

    private fun preferences() = context.applicationContext.getSharedPreferences(PreferencesName, Context.MODE_PRIVATE)

    private companion object {
        const val PreferencesName = "library_filters"
        const val OpenKey = "docked_open"
    }
}

@Composable
internal fun rememberLibraryFilterDockState(): LibraryFilterDockState {
    val context = LocalContext.current
    val state = remember { LibraryFilterDockState(context) }
    LaunchedEffect(state) { state.load() }
    return state
}
