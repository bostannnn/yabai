package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppTonalIconButton
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The period's name, its year quieter, and the arrows that move it; Month / Year at the end, or on a line of
 * its own on phones. No "Journal" above it: the rail or the drawer says it.
 */
@Composable
internal fun JournalHeader(
    title: String,
    scope: JournalStatsScope,
    onScopeSelected: (JournalStatsScope) -> Unit,
    canNavigatePrevious: Boolean,
    canNavigateNext: Boolean,
    onPrevious: () -> Unit,
    onNext: () -> Unit,
    compact: Boolean,
    modifier: Modifier = Modifier,
) {
    val segmented = @Composable { segmentModifier: Modifier ->
        AppSegmentedRow(modifier = segmentModifier) {
            JournalStatsScope.entries.forEach { entry ->
                AppSegment(
                    selected = scope == entry, solid = true, onClick = { onScopeSelected(entry) },
                    label = { Text(text = entry.label) },
                )
            }
        }
    }
    val periodTitle = @Composable { titleModifier: Modifier ->
        val quiet = LocalLoopColors.current.muted
        Text(
            text = buildAnnotatedString {
                append(title.substringBefore(' '))
                if (' ' in title) {
                    withStyle(SpanStyle(color = quiet, fontWeight = FontWeight.Medium)) { append(" " + title.substringAfter(' ')) }
                }
            },
            color = LocalLoopColors.current.onBackground,
            modifier = titleModifier.semantics { heading() },
            style = MaterialTheme.typography.headlineMedium.copy(
                fontSize = if (compact) 28.sp else 36.sp,
                lineHeight = if (compact) 34.sp else 42.sp,
                letterSpacing = (-0.045).em,
            ),
            fontWeight = FontWeight.ExtraBold,
            maxLines = 1,
        )
    }
    val arrows = @Composable {
        Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            PeriodArrow(AppIcons.KeyboardArrowLeft, "Previous period", canNavigatePrevious, onPrevious)
            PeriodArrow(AppIcons.KeyboardArrowRight, "Next period", canNavigateNext, onNext)
        }
    }
    if (compact) {
        Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                periodTitle(Modifier.weight(1f))
                arrows()
            }
            segmented(Modifier.fillMaxWidth())
        }
    } else {
        Row(
            modifier, verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            periodTitle(Modifier)
            Box(Modifier.weight(1f)) { arrows() }
            segmented(Modifier.width(240.dp))
        }
    }
}

@Composable
private fun PeriodArrow(icon: ImageVector, description: String, enabled: Boolean, onClick: () -> Unit) {
    val colors = LocalLoopColors.current
    AppTonalIconButton(
        onClick = onClick, enabled = enabled, shape = CircleShape,
        colors = AppButtonDefaults.tonalIconColors(containerColor = colors.soft, contentColor = colors.onBackground),
    ) { Icon(imageVector = icon, contentDescription = description) }
}
