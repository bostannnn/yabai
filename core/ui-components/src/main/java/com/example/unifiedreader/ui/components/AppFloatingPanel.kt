package com.example.unifiedreader.ui.components

import androidx.compose.ui.Alignment
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Where an [AppAdaptiveSheet] sits on a wide screen. Under the compact width every placement is a bottom sheet. */
enum class AppFloatingPanelPlacement {
    /** Full-height panel docked to the start edge (a table of contents). */
    Start,

    /** Full-height panel docked to the end edge (settings with many controls). */
    End,

    /** Content-sized card under a button at the end of the top bar (quick settings). */
    TopEnd,
}

/** How an [AppAdaptiveSheet] is laid out once the screen width is known. */
enum class AppFloatingPanelMode {
    EdgePanel,
    AnchoredCard,
    BottomSheet,
}

data class AppFloatingPanelLayout(
    val mode: AppFloatingPanelMode,
    val alignment: Alignment,
    /** Null means the panel fills the width (the bottom sheet). */
    val width: Dp?,
    val fillHeight: Boolean,
)

/**
 * The placement rule, kept pure so it can be tested: wider windows get the requested
 * placement, compact ones get a bottom sheet whatever was asked.
 */
fun resolveAppFloatingPanelLayout(
    placement: AppFloatingPanelPlacement,
    windowWidth: AppWindowWidth,
    width: Dp,
): AppFloatingPanelLayout {
    if (windowWidth == AppWindowWidth.Compact) {
        return AppFloatingPanelLayout(
            mode = AppFloatingPanelMode.BottomSheet,
            alignment = Alignment.BottomCenter,
            width = null,
            fillHeight = false,
        )
    }
    return when (placement) {
        AppFloatingPanelPlacement.Start -> AppFloatingPanelLayout(
            mode = AppFloatingPanelMode.EdgePanel,
            alignment = Alignment.CenterStart,
            width = width,
            fillHeight = true,
        )

        AppFloatingPanelPlacement.End -> AppFloatingPanelLayout(
            mode = AppFloatingPanelMode.EdgePanel,
            alignment = Alignment.CenterEnd,
            width = width,
            fillHeight = true,
        )

        AppFloatingPanelPlacement.TopEnd -> AppFloatingPanelLayout(
            mode = AppFloatingPanelMode.AnchoredCard,
            alignment = Alignment.TopEnd,
            width = width,
            fillHeight = false,
        )
    }
}

object AppFloatingPanelDefaults {
    fun width(placement: AppFloatingPanelPlacement): Dp = when (placement) {
        AppFloatingPanelPlacement.Start -> 360.dp
        AppFloatingPanelPlacement.End,
        AppFloatingPanelPlacement.TopEnd -> AppSideSheetDefaults.width
    }
}
