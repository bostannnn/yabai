package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.ContentTransform
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import com.example.unifiedreader.ui.theme.AppMotion
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import com.example.unifiedreader.feature.library.LibraryBrowseTopBarContainer
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTonalIconButton
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.appBadgeDot
import com.example.unifiedreader.ui.components.appBarOnSheet
import com.example.unifiedreader.ui.components.appScreenTransform
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection

/**
 * The settings bar. The hub has no name in it (the rail or the drawer already says Settings); a
 * page opened over the hub shows Back and its [title] beside it, as large as a heading. No glass until something scrolls under it.
 */
@Composable
fun SettingsTopBar(
    title: String?,
    onDrawerClick: (() -> Unit)?,
    onBack: (() -> Unit)?,
    scrolled: Boolean = false,
) {
    val empty = title == null && onDrawerClick == null && onBack == null
    ThemedTopBarContainer(Modifier.appBarOnSheet(), surfaceVisible = scrolled && !empty, scrimVisible = scrolled) {
        // A settings page's title and back arrow change with the page, in step with its slide.
        AnimatedContent(
            targetState = title to onBack,
            contentKey = { (shownTitle, _) -> shownTitle },
            transitionSpec = { topBarFadeThrough() },
            contentAlignment = Alignment.CenterStart,
            label = "settingsTopBar",
        ) { (title, onBack) ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (onBack != null) {
                    AppTonalIconButton(onClick = onBack) {
                        Icon(imageVector = AppIcons.ArrowBack, contentDescription = "Back")
                    }
                } else if (onDrawerClick != null) {
                    DrawerMenuButton(onClick = onDrawerClick)
                }
                if (title != null) {
                    // The page's own heading. A long name or larger text shrinks it before anything is cut.
                    val heading = MaterialTheme.typography.headlineMedium
                    Text(
                        text = title,
                        style = heading,
                        color = LocalLoopColors.current.onBackground,
                        autoSize = TextAutoSize.StepBased(
                            minFontSize = MaterialTheme.typography.titleMedium.fontSize, maxFontSize = heading.fontSize,
                        ),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f, fill = false).semantics { heading() },
                    )
                }
            }
        }
    }
}

/**
 * The bar's half of a screen change: the old bar fades out and the new one fades in on the same
 * timing as [com.example.unifiedreader.ui.components.AppScreenHost]'s fade-through, so bar and
 * screen change together.
 */
internal fun topBarFadeThrough(): ContentTransform = ContentTransform(
    targetContentEnter = fadeIn(
        tween(
            durationMillis = AppMotion.screenFadeInMillis,
            delayMillis = AppMotion.screenFadeOutMillis,
            easing = LinearOutSlowInEasing,
        ),
    ),
    initialContentExit = fadeOut(tween(AppMotion.screenFadeOutMillis, easing = LinearEasing)),
    sizeTransform = null,
)

/** Beside the rail the bar lies on the screen's sheet, so it comes and goes with what is on it. */
@Composable
internal fun rememberTopLevelBarChange(): (TopLevelDestination) -> ContentTransform {
    val onSheet = LocalAppBackLayer.current != null
    val direction = LocalLayoutDirection.current
    val density = LocalDensity.current
    return remember(onSheet, direction, density) {
        { to ->
            when {
                !onSheet -> topBarFadeThrough()
                to == TopLevelDestination.Library -> appScreenTransform(AppScreenTransition.SheetOut, direction, density)
                else -> appScreenTransform(AppScreenTransition.SheetIn, direction, density)
            }
        }
    }
}

/**
 * The journal's bar: only the menu button, and only where neither the rail nor the dock shows (a phone on
 * its side); the journal's period is its title. The button gets its own round ground once something scrolls
 * under it: a whole bar would cover the journal to hold one button.
 */
@Composable
fun JournalTopBar(
    onDrawerClick: (() -> Unit)?,
    scrolled: Boolean = false,
) {
    ThemedTopBarContainer(Modifier.appBarOnSheet(), surfaceVisible = false, scrimVisible = scrolled) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (onDrawerClick != null) {
                val ground = if (scrolled) LocalLoopColors.current.raised else Color.Transparent
                Box(Modifier.background(ground, CircleShape)) { DrawerMenuButton(onClick = onDrawerClick) }
            }
        }
    }
}

@Composable
internal fun ThemedTopBarContainer(
    modifier: Modifier = Modifier,
    surfaceVisible: Boolean = true,
    scrimVisible: Boolean = surfaceVisible,
    containerColor: Color? = null,
    content: @Composable BoxWithConstraintsScope.() -> Unit,
) {
    LibraryBrowseTopBarContainer(
        modifier = modifier,
        surfaceVisible = surfaceVisible,
        scrimVisible = scrimVisible,
        containerColor = containerColor,
        content = content,
    )
}

/** True while something waits in the drawer (an app update), to dot the menu button. */
val LocalDrawerButtonDot = staticCompositionLocalOf { false }

@Composable
internal fun DrawerMenuButton(onClick: () -> Unit) {
    val hasDot = LocalDrawerButtonDot.current
    AppIconButton(onClick = onClick) {
        Icon(
            imageVector = AppIcons.Menu,
            tint = MaterialTheme.colorScheme.onBackground,
            contentDescription = if (hasDot) "Open navigation drawer, update available" else "Open navigation drawer",
            modifier = Modifier.appBadgeDot(visible = hasDot, color = MaterialTheme.colorScheme.primary),
        )
    }
}
