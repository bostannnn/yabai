package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** How large a round button is drawn: its circle and the icon in it. Its touch is 48 in every size. */
@Immutable
class LoopIconButtonSize(val surface: Dp, val icon: Dp) {
    companion object {
        /** In the app's bar and on its own. */
        val Bar = LoopIconButtonSize(surface = 41.dp, icon = 23.dp)

        /** In the row over a wide tablet's covers, as high as Filter and Sort beside it. */
        val Command = LoopIconButtonSize(surface = 38.dp, icon = 18.dp)
    }
}

/** The size of the round buttons in this place. */
val LocalLoopIconButtonSize = staticCompositionLocalOf { LoopIconButtonSize.Bar }
