package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import com.example.unifiedreader.ui.components.AppBookPlace
import com.example.unifiedreader.ui.components.LocalAppBookPlaces

// The same book may appear in Continue, a shelf and the grid. Bind the button to
// its own jacket and resolve screen pixels only when the button is activated.
internal val LocalBookJacket = staticCompositionLocalOf<BookJacket?> { null }

internal class BookJacket(val id: String, kind: String) {
    val place = AppBookPlace(id, kind)
    val modifier get() = place.modifier

    /** A comic series: the issues its pile shows, so its page can show the same ones. */
    var stack: LibrarySeriesStack? = null
}

@Composable
internal fun rememberBookJacket(id: String, kind: String, stack: LibrarySeriesStack? = null): BookJacket {
    val jacket = remember(id, kind) { BookJacket(id, kind) }
    SideEffect { jacket.stack = stack }
    LocalAppBookPlaces.current?.Register(jacket.place)
    return jacket
}

@Composable
internal fun rememberBookDetails(
    jacket: BookJacket?,
    open: () -> Unit,
): () -> Unit = rememberBookDetails({ jacket }, open)

/** For a cover that is only known when its book is opened: the one in front of the pile. */
@Composable
internal fun rememberBookDetails(
    jacket: () -> BookJacket?,
    open: () -> Unit,
): () -> Unit {
    val host = LocalHeader.current
    return {
        host?.bookOrigin = jacket()
        open()
    }
}

/** Keep the original route through related pages. A restored or external page
 * without a matching source uses the usual Material motion. */
@Composable
internal fun rememberBookOrigin(id: String): BookJacket? {
    val host = LocalHeader.current
    val origin = remember(host) { host?.bookOrigin?.takeIf { it.id == id } }
    DisposableEffect(host) {
        onDispose { host?.bookOrigin = null }
    }
    return origin
}
