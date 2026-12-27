package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.appActionWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.util.concurrent.TimeUnit

@Composable
internal fun ListActions(
    list: UserList,
    ink: ListPageInk,
    onEdit: () -> Unit,
    onAddBooks: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    if (list.smart == null && list.kind == UserListKind.ServerMagicShelf) return
    FlowRow(
        modifier,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        if (list.smart != null) {
            HeaderAction("Change filters", AppIcons.Tune, ink, onEdit)
        } else {
            onAddBooks?.let { HeaderAction("Add books", AppIcons.Add, ink, it) }
            HeaderAction("Edit", AppIcons.Edit, ink, onEdit)
        }
    }
}

@Composable
internal fun ListRules(list: UserList, ink: ListPageInk, onEdit: () -> Unit) {
    val rules = list.smart?.rules ?: return
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        rules.pills().forEach { pill ->
            Text(
                pill,
                Modifier.glass(ink, CircleShape).clickable(enabled = list.isEditable, onClickLabel = "Change filters", onClick = onEdit)
                    .padding(horizontal = AppLayout.gridGap, vertical = AppLayout.headingGap),
                color = ink.first, fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold,
            )
        }
    }
}

/** What puts books into a list you can't edit here; null for the ones you can. */
internal fun UserList.howItFills(): String? = when {
    kind == UserListKind.Stalled -> "Started, then left for ${TimeUnit.MILLISECONDS.toDays(StalledAfterMillis)} days."
    kind == UserListKind.ServerMagicShelf && smart?.rules == null ->
        server?.let { "Change these rules in ${it.sourceType.displayName()}'s web app." }
    else -> null
}

@Composable
private fun HeaderAction(label: String, icon: ImageVector, ink: ListPageInk, onClick: () -> Unit) {
    Row(
        Modifier.heightIn(min = ActionHeight).glass(ink, CircleShape).clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = AppLayout.gridGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap), verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, Modifier.size(ActionIcon), tint = ink.first)
        Text(label, color = ink.first, fontSize = 15.sp, fontWeight = FontWeight.Bold)
    }
}

@Composable
internal fun FirstBooksButton(onAddBooks: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    AppButton(
        onClick = onAddBooks,
        modifier = modifier.appActionWidth(),
        colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
    ) {
        Icon(AppIcons.Add, null)
        Text("Add books", Modifier.padding(start = AppLayout.headingGap))
    }
}

/** A light pane on the colour, a grey one on paper; in High Contrast an outline. */
@Composable
internal fun Modifier.glass(ink: ListPageInk, shape: Shape): Modifier = clip(shape).then(
    when {
        ink.onColour -> Modifier.background(ink.first.copy(alpha = GlassFill)).border(1.dp, ink.first.copy(alpha = GlassEdge), shape)
        LocalLoopColors.current.highContrast -> Modifier.border(1.dp, ink.second, shape)
        else -> Modifier.background(ink.first.copy(alpha = PaperFill))
    },
)

private const val GlassFill = 0.14f
private const val PaperFill = 0.07f
private const val GlassEdge = 0.12f
private val ActionHeight = 44.dp
private val ActionIcon = 18.dp
