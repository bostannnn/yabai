package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors
import com.example.unifiedreader.ui.theme.loopColors
import com.example.unifiedreader.ui.theme.wallpaperColorScheme

@Composable
internal fun ThemeSettingsPage(
    themeMode: ThemeMode,
    onThemeModeSelected: (ThemeMode) -> Unit,
    contentTopInset: Dp,
    horizontalPadding: Dp,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val dark = isSystemInDarkTheme()
    val wallpaper = remember(context, dark) { wallpaperColorScheme(context, dark) }
    val options = (ThemeMode.settingsEntries + themeMode).distinct()
        .filterNot { it.followsDevice || (it.usesDynamicColor && wallpaper == null) }
    SettingsPageContainer(
        contentTopInset = contentTopInset,
        modifier = modifier,
        horizontalPadding = horizontalPadding,
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(
                    "Follow device appearance", style = MaterialTheme.typography.titleMedium,
                    color = LocalLoopColors.current.onBackground,
                )
                Text(
                    "Paper by day, Graphite by night", style = MaterialTheme.typography.bodyMedium,
                    color = LocalLoopColors.current.muted,
                )
            }
            AppSwitch(
                checked = themeMode.followsDevice,
                onCheckedChange = { follow ->
                    onThemeModeSelected(if (follow) ThemeMode.FollowDevice else if (dark) ThemeMode.Graphite else ThemeMode.Paper)
                },
                modifier = Modifier.semantics { contentDescription = "Follow device appearance" },
            )
        }
        AppDivider()
        themeTileGroups(options).forEach { (label, groupOptions) ->
            ThemeTileGroup(
                label = label,
                options = groupOptions,
                selected = themeMode,
                onSelected = onThemeModeSelected,
                wallpaper = wallpaper,
            )
        }
    }
}

/**
 * The theme page's groups, each with its heading, in Loop's order: Dark, Light, then the wallpaper's
 * colours, which are dark on a device in dark mode and so can't sit under Light. Following the
 * device is the page's switch, not a tile.
 */
internal fun themeTileGroups(options: List<ThemeMode>): List<Pair<String, List<ThemeMode>>> = listOf(
    "Dark" to options.filter(ThemeMode::isDark),
    "Light" to options.filterNot { option -> option.isDark || option.followsDeviceAppearance },
    "From this device" to options.filter(ThemeMode::usesDynamicColor),
).filter { (_, groupOptions) -> groupOptions.isNotEmpty() }

@Composable
private fun ThemeTileGroup(
    label: String,
    options: List<ThemeMode>,
    selected: ThemeMode,
    onSelected: (ThemeMode) -> Unit,
    wallpaper: ColorScheme?,
) {
    if (options.isEmpty()) return
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        AppSectionHeading(label)
        BoxWithConstraints {
            val columns = (maxWidth / ThemeTileMinWidth).toInt().coerceIn(2, 4)
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                options.chunked(columns).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        row.forEach { option ->
                            ThemeTile(
                                option = option,
                                selected = option == selected.resolved(isSystemInDarkTheme()),
                                partOfDay = option.partOfDay().takeIf { selected.followsDevice },
                                onClick = { onSelected(option) },
                                scheme = wallpaper.takeIf { option.usesDynamicColor } ?: MaterialTheme.colorScheme,
                                modifier = Modifier.weight(1f),
                            )
                        }
                        repeat(columns - row.size) {
                            Spacer(modifier = Modifier.weight(1f))
                        }
                    }
                }
            }
        }
    }
}

/** When the theme shows while the device decides; null for a theme it never picks. */
private fun ThemeMode.partOfDay(): String? = when (this) {
    ThemeMode.FollowDevice.resolved(deviceIsDark = false) -> "by day"
    ThemeMode.FollowDevice.resolved(deviceIsDark = true) -> "by night"
    else -> null
}

/** The theme in use has the accent's ring; its other half, waiting for day or night, a quieter one. */
@Composable
private fun ThemeTile(
    option: ThemeMode,
    selected: Boolean,
    partOfDay: String?,
    onClick: () -> Unit,
    scheme: ColorScheme,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    val preview = loopColors(option.storageValue, scheme)
    val shape = RoundedCornerShape(LoopLayout.controlRadius)
    Column(
        modifier.selectable(selected, role = Role.RadioButton, onClick = onClick),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 72.dp)
                .background(preview.background, shape)
                .border(
                    width = if (selected || partOfDay != null) 2.dp else 1.dp,
                    color = if (selected) colors.action else if (partOfDay != null) colors.edge else colors.hair,
                    shape = shape,
                )
                .padding(horizontal = AppLayout.inset),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                "Aa", Modifier.weight(1f).clearAndSetSemantics {}, color = preview.action,
                fontFamily = FontFamily.Serif, fontWeight = FontWeight.Bold, fontSize = 32.sp,
            )
            ThemeDot(preview)
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(option.label, color = colors.onBackground, style = MaterialTheme.typography.labelLarge)
            partOfDay?.let { Text(it, color = colors.muted, style = MaterialTheme.typography.labelLarge) }
            if (selected) Icon(AppIcons.Check, null, tint = colors.action, modifier = Modifier.size(18.dp))
        }
    }
}

@Composable
internal fun ThemeDot(colors: LoopColors = LocalLoopColors.current) {
    Box(Modifier.size(32.dp).border(1.dp, colors.hair, CircleShape), contentAlignment = Alignment.Center) {
        Box(Modifier.size(13.dp).background(colors.action, CircleShape))
    }
}

private val ThemeTileMinWidth: Dp = 200.dp
