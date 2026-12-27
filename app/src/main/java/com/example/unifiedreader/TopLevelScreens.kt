package com.example.unifiedreader

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.feature.library.LocalLibraryDockInset
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.ui.components.AppScreenBack
import com.example.unifiedreader.ui.components.AppSheetHost
import com.example.unifiedreader.ui.components.LocalAppDockInset
import com.example.unifiedreader.ui.components.LocalAppRailRoom
import com.example.unifiedreader.ui.components.appGlassSource

/**
 * The top-level screens and the change from one to the next. They fill the window up to its edges, so the library's
 * colour can go on under the status bar while it fades in; so does a list's page; the other screens start below it, as
 * does the library's own content ([LibraryScreens]). Beside the rail each is a sheet on the colour of the book in
 * front ([AppSheetHost]). Back goes to the Library first ([backTarget]), after whatever is open on the screen.
 */
@Composable
internal fun TopLevelScreens(
    topLevel: TopLevelDestination,
    edges: PaddingValues,
    onSelected: (TopLevelDestination) -> Unit,
    content: @Composable (TopLevelDestination) -> Unit,
) {
    CompositionLocalProvider(LocalLibraryEdges provides edges, LocalAppDockInset provides LocalLibraryDockInset.current) {
        Box(Modifier.fillMaxSize().reachingOut(edges, LocalAppRailRoom.current).appGlassSource()) {
            val back = topLevel.backTarget()?.let { target -> AppScreenBack(target) { onSelected(target) } }
            AppSheetHost(
                topLevel, edges, hasOwnSheet = { it == TopLevelDestination.Library }, Modifier.fillMaxSize(), back,
            ) { shown ->
                Box(if (shown.reachesEdges) Modifier else Modifier.padding(edges)) { content(shown) }
            }
        }
    }
}

/** Screens with a book's colour at the back: it goes on under the bars, and they keep their content clear themselves. */
internal val TopLevelDestination.reachesEdges: Boolean
    get() = this == TopLevelDestination.Library || this == TopLevelDestination.Lists

/** Where Back leads from a top-level screen with nothing open on it; from the Library it leaves the app. */
internal fun TopLevelDestination.backTarget(): TopLevelDestination? =
    TopLevelDestination.Library.takeIf { this != it }

/** Measured as large as the window, without the padding of [edges] and the [rail] around it, and placed over both. */
private fun Modifier.reachingOut(edges: PaddingValues, rail: Dp): Modifier = layout { measurable, constraints ->
    val ltr = layoutDirection == LayoutDirection.Ltr
    val left = edges.calculateLeftPadding(layoutDirection).roundToPx() + if (ltr) rail.roundToPx() else 0
    val right = edges.calculateRightPadding(layoutDirection).roundToPx() + if (ltr) 0 else rail.roundToPx()
    val top = edges.calculateTopPadding().roundToPx()
    val bottom = edges.calculateBottomPadding().roundToPx()
    val placeable = measurable.measure(
        Constraints.fixed(constraints.maxWidth + left + right, constraints.maxHeight + top + bottom),
    )
    layout(constraints.maxWidth, constraints.maxHeight) { placeable.place(-left, -top) }
}
