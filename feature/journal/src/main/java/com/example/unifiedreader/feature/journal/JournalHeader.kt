package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppFittedSegment
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPlaceTab
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppTonalIconButton
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The period and arrows stay with both switches as the journal scrolls. */
@Composable
internal fun JournalHeader(
    title: String,
    selection: JournalSelection,
    canNavigatePrevious: Boolean,
    canNavigateNext: Boolean,
    onPrevious: () -> Unit,
    onNext: () -> Unit,
    compact: Boolean,
    modifier: Modifier = Modifier,
    tabs: List<AppPlaceTab> = emptyList(),
) {
    JournalHeaderLayout(
        tabs = tabs,
        title = { PeriodTitle(title, compact) },
        navigation = {
            Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                PeriodArrow(AppIcons.KeyboardArrowLeft, "Previous period", canNavigatePrevious, onPrevious)
                PeriodArrow(AppIcons.KeyboardArrowRight, "Next period", canNavigateNext, onNext)
            }
        },
        modifier = modifier,
    ) { stack, wrap -> JournalSwitches(selection, stack, wrap) }
}

@Composable
private fun PeriodTitle(title: String, compact: Boolean) {
    val quiet = LocalLoopColors.current.muted
    BasicText(
        text = buildAnnotatedString {
            append(title.substringBefore(' '))
            if (' ' in title) {
                withStyle(SpanStyle(color = quiet, fontWeight = FontWeight.Medium)) { append(" " + title.substringAfter(' ')) }
            }
        },
        modifier = Modifier.semantics { heading() },
        style = MaterialTheme.typography.headlineMedium.copy(
            color = LocalLoopColors.current.onBackground,
            fontWeight = FontWeight.ExtraBold,
            fontSize = if (compact) 28.sp else 36.sp,
            lineHeight = if (compact) 34.sp else 42.sp,
            letterSpacing = (-0.045).em,
        ),
    )
}

@Composable
private fun JournalSwitches(selection: JournalSelection, stack: Boolean, wrap: Boolean) {
    val views = @Composable { modifier: Modifier ->
        AppSegmentedRow(modifier) {
            JournalView.entries.forEach { view ->
                AppFittedSegment(view.label, selection.view == view, onClick = { selection.view = view }, wrap = wrap)
            }
        }
    }
    val scopes = @Composable { modifier: Modifier ->
        AppSegmentedRow(modifier) {
            JournalStatsScope.entries.forEach { scope ->
                AppFittedSegment(scope.label, selection.scope == scope, onClick = { selection.scope = scope }, wrap = wrap)
            }
        }
    }
    if (stack) {
        Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            views(Modifier.fillMaxWidth())
            scopes(Modifier.fillMaxWidth())
        }
    } else {
        Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            views(Modifier.weight(1f))
            scopes(Modifier.weight(1f))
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
