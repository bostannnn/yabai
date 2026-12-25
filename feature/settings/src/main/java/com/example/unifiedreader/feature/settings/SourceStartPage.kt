package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.navigation.SourceMark
import com.example.unifiedreader.feature.navigation.markColor
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTonalIconButton
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

/**
 * A page of the first launch: a [statement] that says where you are, and the [actions] that take you on. Expanded they
 * stand side by side in the middle of the window; narrower they are one column, in the middle too unless it holds a
 * form ([startsAtTop]), which the keyboard would otherwise move.
 */
@Composable
internal fun SourceStartPage(
    bar: SourceStartBar?,
    statement: @Composable ColumnScope.() -> Unit,
    startsAtTop: Boolean = false,
    actions: @Composable ColumnScope.() -> Unit,
) {
    val wide = startsWide()
    Column(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
        bar?.let { SourceStartBarRow(it) }
        BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
            val height = maxHeight
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .heightIn(min = height)
                    .padding(horizontal = appGutter(), vertical = AppLayout.gridGap),
                contentAlignment = if (startsAtTop && !wide) Alignment.TopCenter else Alignment.Center,
            ) {
                if (wide) {
                    Row(
                        modifier = Modifier.widthIn(max = LoopSettingsLayout.startWidth).fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap * 2),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column(Modifier.weight(1f), content = statement)
                        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterEnd) {
                            Column(Modifier.widthIn(max = LoopSettingsLayout.startActionsWidth).fillMaxWidth(), content = actions)
                        }
                    }
                } else {
                    Column(
                        modifier = Modifier.widthIn(max = LoopSettingsLayout.formWidth).fillMaxWidth(),
                        verticalArrangement = Arrangement.spacedBy(AppLayout.sectionGap),
                    ) {
                        Column(content = statement)
                        Column(content = actions)
                    }
                }
            }
        }
    }
}

/** The line over a page of the first launch: Back, and what this is ("Add a source", "Reconnect"). */
internal class SourceStartBar(val title: String, val onBack: () -> Unit)

@Composable
private fun SourceStartBarRow(bar: SourceStartBar) {
    Row(
        modifier = Modifier.fillMaxWidth().height(AppTopBarDefaults.height).padding(horizontal = appGutter()),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        val color = LocalLoopColors.current.onBackground
        AppTonalIconButton(onClick = bar.onBack) {
            Icon(AppIcons.ArrowBack, contentDescription = "Back", tint = color)
        }
        Text(bar.title, style = MaterialTheme.typography.titleLarge, color = color)
    }
}

/** The first launch's words are the page: larger where they have a column of their own. */
@Composable
internal fun startsWide(): Boolean = currentAppWindowWidth() == AppWindowWidth.Expanded

/** A statement's headline, with [accented] in the book face and its [accent] on the end. */
@Composable
internal fun SourceStartHeadline(text: String, modifier: Modifier = Modifier, accented: String? = null, accent: Color = Color.Unspecified) {
    val style = headlineStyle(startsWide())
    Text(
        text = buildAnnotatedString {
            append(text)
            if (accented != null) {
                val book = LoopType.title.copy(color = accent, fontStyle = FontStyle.Italic, fontSize = style.fontSize * BookFaceScale)
                withStyle(book.toSpanStyle()) { append(accented) }
            }
        },
        style = style,
        color = LocalLoopColors.current.onBackground,
        modifier = modifier.padding(top = AppLayout.gridGap).semantics { heading() },
    )
}

@Composable
private fun headlineStyle(wide: Boolean): TextStyle = MaterialTheme.typography.displaySmall.copy(
    fontWeight = FontWeight.ExtraBold,
    fontSize = if (wide) 60.sp else 44.sp,
    lineHeight = if (wide) 62.sp else 47.sp,
    letterSpacing = if (wide) (-3).sp else (-2).sp,
)

/** Crimson reads smaller than Manrope at one size. */
private const val BookFaceScale = 1.14f

/** Whose page this is, and what it says: "Kavita", then [status], or "Connect to Kavita". */
@Composable
internal fun SourceHeading(source: SourceType, status: String? = null) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        SourceMark(source)
        Text(
            source.displayName(), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
            color = LocalLoopColors.current.onBackground,
        )
    }
    if (status != null) {
        SourceStartHeadline(status)
    } else {
        SourceStartHeadline("Connect to\n", accented = source.displayName(), accent = source.markColor())
    }
}

@Composable
internal fun SourceStartLead(text: String, modifier: Modifier = Modifier) {
    Text(
        text = text,
        style = if (startsWide()) LoopType.synopsis.copy(fontSize = 22.sp, lineHeight = 29.sp) else LoopType.synopsis,
        color = LocalLoopColors.current.muted,
        modifier = modifier.padding(top = AppLayout.headingGap),
    )
}
