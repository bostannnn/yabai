package com.example.unifiedreader.feature.library

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.edit

/** How much of a wide tablet's window the library's list takes, from the widest list to the narrowest. */
enum class LibraryWidth(internal val label: String) {
    /** All of it: the rail is gone, and the band behind the clock has the list's colour. */
    Full("The whole window"),
    Rail("Beside the navigation"),

    /** The books in progress as one narrow column beside the list. */
    Strip("Beside the small covers"),
    Pane("Beside the reading pane"),
}

/** The width is one choice for the whole app. It is kept over a restart. */
class LibraryWidthStore internal constructor(private val preferences: SharedPreferences) {
    internal var width: LibraryWidth
        get() = read(WidthKey) ?: LibraryWidth.Pane
        set(value) = preferences.edit { putString(WidthKey, value.name) }

    /** What the list goes back to from the whole window on a page that has no books beside it. */
    internal var beside: LibraryWidth
        get() = read(BesideKey)?.takeIf { it != LibraryWidth.Full } ?: LibraryWidth.Pane
        set(value) = preferences.edit { putString(BesideKey, value.name) }

    private fun read(key: String): LibraryWidth? = preferences.getString(key, null)?.let { name ->
        LibraryWidth.entries.firstOrNull { it.name == name }
    }

    private companion object {
        const val WidthKey = "width"
        const val BesideKey = "beside"
    }
}

@Composable
fun rememberLibraryWidthStore(): LibraryWidthStore {
    val context = LocalContext.current.applicationContext
    return remember(context) { LibraryWidthStore(context.getSharedPreferences("library_width", Context.MODE_PRIVATE)) }
}
