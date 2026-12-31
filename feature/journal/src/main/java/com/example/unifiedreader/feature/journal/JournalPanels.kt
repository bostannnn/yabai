package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import com.example.unifiedreader.ui.theme.LoopType

/**
 * One of the journal's panels, in its own [light]: the same dark, coloured panel in every theme, and a plain
 * raised one on a high-contrast theme. Each panel is as tall as its content.
 * Inside, the theme's colours are the light's, so the kit's buttons,
 * bars and text come out right. A sheet opened from a panel belongs outside it, or it would be lit too.
 */
@Composable
internal fun JournalPanel(
    light: LoopLight,
    modifier: Modifier = Modifier,
    beam: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    val plain = LocalLoopColors.current.highContrast
    JournalLightTheme(light) {
        val colors = LocalLoopColors.current
        AppPanel(
            modifier = modifier.fillMaxWidth(),
            color = if (plain) colors.raised else light.ground,
            contentColor = colors.onBackground,
            border = BorderStroke(1.dp, if (plain) colors.hair else LoopLight.ink.copy(alpha = EdgeAlpha)),
        ) {
            Box(Modifier.fillMaxWidth()) {
                if (!plain) Box(Modifier.matchParentSize().graphicsLayer().journalLight(light, beam))
                Column(Modifier.fillMaxWidth().padding(AppLayout.inset), content = content)
            }
        }
    }
}

@Composable
private fun JournalLightTheme(light: LoopLight, content: @Composable () -> Unit) {
    val colors = LocalLoopColors.current
    if (colors.highContrast) {
        // White on black: the peak hour and the finished days take the theme's one colour.
        CompositionLocalProvider(LocalLoopColors provides colors.copy(highlight = colors.spot), content = content)
        return
    }
    val lit = remember(colors, light) {
        colors.copy(
            background = light.ground, onBackground = LoopLight.ink, raised = light.fade, muted = LoopLight.quietInk,
            primary = light.accent, onPrimary = light.ground, action = light.accent, onAction = light.ground,
            positive = light.accent, highlight = LoopLight.peak,
        )
    }
    val scheme = MaterialTheme.colorScheme
    val litScheme = remember(scheme, light) {
        scheme.copy(
            surface = light.ground, onSurface = LoopLight.ink, onSurfaceVariant = LoopLight.quietInk,
            primary = light.accent, onPrimary = light.ground,
            surfaceContainerHigh = LoopLight.ink.copy(alpha = TrackAlpha),
            surfaceContainerHighest = LoopLight.ink.copy(alpha = TrackAlpha),
        )
    }
    CompositionLocalProvider(LocalLoopColors provides lit) {
        MaterialTheme(colorScheme = litScheme, content = content)
    }
}

/** A figure at the top of a panel, "12 days read", over one quiet [line], with an action or a key at its end. */
@Composable
internal fun JournalFigure(
    value: String,
    label: String,
    line: String? = null,
    trailing: (@Composable () -> Unit)? = null,
) {
    val accent = LocalLoopColors.current.action
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Row(
                Modifier.semantics(mergeDescendants = true) { heading() },
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            ) {
                Text(
                    text = value, modifier = Modifier.alignByBaseline(), color = accent,
                    style = journalFigureStyle(if (compact) 42.sp else 54.sp), maxLines = 1,
                )
                Text(
                    text = label, modifier = Modifier.alignByBaseline(), color = accent,
                    style = MaterialTheme.typography.titleMedium.copy(fontSize = if (compact) 17.sp else 20.sp),
                    fontWeight = FontWeight.Bold,
                )
            }
            line?.let { Text(it, style = MaterialTheme.typography.bodyMedium, color = LocalLoopColors.current.muted) }
        }
        trailing?.invoke()
    }
}

/** A panel's name where it opens with no figure, "Ratings", with how many beside it. */
@Composable
internal fun JournalPanelTitle(
    title: String,
    count: Int? = null,
    line: String? = null,
    trailing: (@Composable () -> Unit)? = null,
) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Row(
                Modifier.semantics(mergeDescendants = true) { heading() },
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            ) {
                Text(
                    text = title, modifier = Modifier.alignByBaseline(),
                    style = MaterialTheme.typography.titleLarge.copy(fontSize = 22.sp, lineHeight = 28.sp),
                    fontWeight = FontWeight.Bold,
                )
                count?.let {
                    Text(
                        text = it.toString(), modifier = Modifier.alignByBaseline(),
                        style = MaterialTheme.typography.titleSmall, color = LocalLoopColors.current.muted,
                    )
                }
            }
            line?.let {
                Text(
                    it, Modifier.journalTimeDescription(it),
                    style = MaterialTheme.typography.bodyMedium, color = LocalLoopColors.current.muted,
                )
            }
        }
        trailing?.invoke()
    }
}

/** "Details ›" and "See all ›" at the end of a panel's heading; [description] says of what. */
@Composable
internal fun JournalPanelLink(text: String, description: String, onClick: () -> Unit) {
    AppTextButton(
        onClick = onClick,
        // The chevron ends on the panel's inset, and the touch area reaches past it.
        modifier = Modifier.offset(x = AppLayout.headingGap).semantics { contentDescription = description },
        colors = AppButtonDefaults.textColors(LocalLoopColors.current.onBackground),
        contentPadding = PaddingValues(horizontal = AppLayout.headingGap),
    ) {
        Text(text)
        Icon(AppIcons.KeyboardArrowRight, contentDescription = null, modifier = Modifier.size(18.dp))
    }
}

@Composable
internal fun journalFigureStyle(size: TextUnit): TextStyle =
    MaterialTheme.typography.displaySmall.merge(LoopType.figure).copy(fontSize = size, lineHeight = size * FigureLine)

private const val EdgeAlpha = 0.12f
private const val TrackAlpha = 0.16f
private const val FigureLine = 1.08f

/** One observation from this panel's figures, with no reserved space when it has none. */
@Composable
internal fun JournalConclusion(sentence: String?, modifier: Modifier = Modifier) {
    if (sentence != null) {
        Text(
            sentence, modifier.padding(top = AppLayout.gridGap),
            style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold,
            color = LocalLoopColors.current.onBackground,
        )
    }
}
