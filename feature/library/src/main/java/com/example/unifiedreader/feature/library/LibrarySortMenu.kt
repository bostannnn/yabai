package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.BoxScope
import androidx.compose.runtime.Composable
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopCommandMenu
import com.example.unifiedreader.ui.components.LoopMenuChoice
import com.example.unifiedreader.ui.components.LoopMenuDivider
import com.example.unifiedreader.ui.components.LoopMenuMore
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.currentAppWindowWidth

/** On a tablet Sort opens at its button. A phone, on its side too, has too little room for that and shows a sheet. */
@Composable
fun librarySortIsMenu(): Boolean =
    currentAppWindowWidth() != AppWindowWidth.Compact && currentAppWindowHeight() != AppWindowHeight.Compact

/**
 * The orders of the list, the chosen one with its direction: picked again, it turns round. A pick closes the menu. How the
 * covers look needs a slider and more taps, so it has a sheet, behind the last row.
 */
@Composable
internal fun BoxScope.LibrarySortMenu(
    expanded: Boolean,
    sections: List<LibraryBrowseOptionSection>,
    onPick: (section: String, option: String) -> Unit,
    onLook: () -> Unit,
    onDismiss: () -> Unit,
) {
    LoopCommandMenu(expanded, onDismiss) {
        sections.forEachIndexed { index, section ->
            if (index > 0) LoopMenuDivider()
            section.options.forEach { option ->
                LoopMenuChoice(
                    option.label, option.selected, count = option.order, enabled = option.enabled,
                    onClick = {
                        onDismiss()
                        onPick(section.id, option.id)
                    },
                )
            }
        }
        LoopMenuDivider()
        LoopMenuMore(LookTitle, {
            onDismiss()
            onLook()
        })
    }
}

internal const val LookTitle = "Cover size and look"
