package com.example.unifiedreader.feature.library.menu

import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal val LibraryItemMenuSize = 32.dp

/** The ⋯ of a book in a tile's caption or at a row's end: tap for its page, hold for its actions. */
@Composable
fun LibraryItemMenuButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    onLongClick: (() -> Unit)? = null,
) {
    Box(
        modifier = modifier
            .size(LibraryItemMenuSize)
            .semantics {
                contentDescription = "More actions"
                role = Role.Button
            }
            .clip(CircleShape)
            .combinedClickable(
                onLongClick = onLongClick,
                onLongClickLabel = "Book actions",
                interactionSource = null,
                indication = ripple(),
                role = Role.Button,
                onClick = onClick,
            ),
        contentAlignment = Alignment.Center,
    ) {
        Icon(LoopIcons.CoverMore, null, Modifier.size(18.dp), tint = LocalLoopColors.current.muted)
    }
}
