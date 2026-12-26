package com.example.unifiedreader.feature.reader.core

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.LoopPageDefaults as Page
import com.example.unifiedreader.ui.components.appPressScale
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal val ReaderPageLabelHeight = 16.sp

/** The picture and its number share a tap target. Selection never changes the picture's size. */
@Composable
fun ReaderPageTile(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    clickLabel: String = "Go to page $label",
    image: @Composable () -> Unit,
) {
    val colors = LocalLoopColors.current
    val interaction = remember { MutableInteractionSource() }
    val selection = animateFloatAsState(if (selected) 1f else 0f, AppMotion.effects(), label = "pageSelection")
    Column(
        modifier = modifier.sizeIn(minWidth = 44.dp, minHeight = 44.dp)
            .appPressScale(interaction).clip(Page.tileShape)
            .drawWithCache {
                val outline = Page.tileShape.createOutline(size, layoutDirection, this)
                // The tile clip trims the outer half of the stroke.
                val ring = Stroke(2 * Page.ring.toPx())
                onDrawBehind {
                    val alpha = selection.value
                    if (alpha > 0f) {
                        drawRect(colors.wash, alpha = alpha)
                        drawOutline(outline, colors.action, alpha = alpha, style = ring)
                    }
                }
            }
            .semantics { this.selected = selected }
            .clickable(
                interactionSource = interaction,
                indication = LocalIndication.current,
                role = Role.Button,
                onClickLabel = clickLabel,
                onClick = onClick,
            )
            .padding(Page.tilePadding),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Page.labelGap),
    ) {
        Box(Modifier.clip(Page.thumbShape)) { image() }
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall.copy(fontSize = 12.sp, fontFeatureSettings = "tnum"),
            lineHeight = ReaderPageLabelHeight,
            fontWeight = FontWeight(690),
            color = colors.onBackground,
            maxLines = 1,
        )
    }
}
