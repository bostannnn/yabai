package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionOnScreen
import androidx.compose.ui.unit.toSize

// The same book may appear in Continue, a shelf and the grid. Bind the button to
// its own jacket and resolve screen pixels only when the button is activated.
internal val LocalBookJacket = staticCompositionLocalOf<BookJacket?> { null }

internal class BookJacket(val id: String) {
    private var coordinates: LayoutCoordinates? = null
    val modifier = Modifier.onGloballyPositioned { coordinates = it }

    fun bounds(): Rect? {
        val node = coordinates?.takeIf { it.isAttached } ?: return null
        return Rect(node.positionOnScreen(), node.size.toSize()).takeUnless { it.isEmpty }
    }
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
