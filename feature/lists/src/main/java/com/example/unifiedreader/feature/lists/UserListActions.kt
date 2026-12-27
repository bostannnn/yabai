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
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.appActionWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun ListActions(list: UserList, ink: ListPageInk, onEdit: () -> Unit, onAddBooks: (() -> Unit)?) {
    if (list.smart == null && list.kind == UserListKind.ServerMagicShelf) return
    FlowRow(
        Modifier.padding(top = AppLayout.headingGap),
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

/** A light pane on the colour. Without one, and in High Contrast, an outline. */
@Composable
internal fun Modifier.glass(ink: ListPageInk, shape: Shape): Modifier = clip(shape).then(
    if (ink.onColour) Modifier.background(ink.first.copy(alpha = GlassFill)).border(1.dp, ink.first.copy(alpha = GlassEdge), shape)
    else Modifier.border(1.dp, ink.second, shape),
)

private const val GlassFill = 0.14f
private const val GlassEdge = 0.12f
private val ActionHeight = 44.dp
private val ActionIcon = 18.dp
