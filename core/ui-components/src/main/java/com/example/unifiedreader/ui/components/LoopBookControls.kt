package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.ui.graphics.Color
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

/** Book artwork can use a cover transition. Other details use the same presentation. */
@Composable
fun LoopDetailSheet(
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    origin: (() -> Rect?)? = null,
    options: AppSheetOptions = AppSheetOptions(width = AppSideSheetDefaults.detailWidth),
    content: @Composable AppSideSheetScope.() -> Unit,
) {
    SheetZoomHost(origin) {
        AppAdaptiveSheet(
            onDismissRequest = onDismissRequest,
            modifier = modifier,
            options = options,
            content = content,
        )
    }
}

@Composable
fun LoopBookHeading(
    title: String,
    metadata: String,
    byline: String?,
    series: String?,
    onSeries: (() -> Unit)?,
    modifier: Modifier = Modifier,
    cover: @Composable (Modifier) -> Unit,
) {
    val colors = LocalLoopColors.current
    BoxWithConstraints(modifier.fillMaxWidth()) {
        val wide = maxWidth >= 450.dp
        val stack = maxWidth < 310.dp || LocalDensity.current.fontScale > 1.3f
        val jacket = Modifier.width(maxWidth * 0.4f).aspectRatio(2f / 3)
        val art = @Composable { cover(jacket.then(LocalSheetZoom.current?.target ?: Modifier).detailJacketDepth()) }
        val details = @Composable {
            Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                Text(
                    metadata, color = colors.action, style = MaterialTheme.typography.labelLarge,
                    fontSize = 13.sp, fontWeight = FontWeight(690),
                )
                Text(
                    title, color = colors.onBackground,
                    style = AppBookType.title(title, if (wide) LoopType.wideTitle.copy(lineHeight = 49.sp) else LoopType.title),
                    modifier = Modifier.semantics { heading() },
                )
                byline?.let {
                    Text(it, color = colors.onBackground, style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight(510))
                }
                if (series != null) {
                    val link = if (onSeries == null) Modifier else Modifier
                        .clickable(role = Role.Button, onClick = onSeries).heightIn(min = 44.dp)
                    Row(link, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(
                            series, color = colors.key, style = MaterialTheme.typography.labelLarge,
                            fontSize = 13.sp, fontWeight = FontWeight(620),
                            modifier = Modifier.weight(1f, fill = false),
                        )
                        if (onSeries != null) Icon(LoopIcons.Right, null, Modifier.size(13.dp), colors.key)
                    }
                }
            }
        }
        if (stack) {
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                art()
                details()
            }
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(21.dp), verticalAlignment = Alignment.CenterVertically) {
                art()
                details()
            }
        }
    }
}

@Composable
fun LoopPrimaryAction(
    label: String,
    icon: ImageVector,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    bookAction: Boolean = false,
) {
    val colors = LocalLoopColors.current
    AppButton(
        onClick = onClick, enabled = enabled,
        modifier = modifier.appActionWidth().heightIn(min = if (bookAction) 56.dp else AppButtonDefaults.height)
            .primaryActionDepth(enabled),
        colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
    ) {
        if (bookAction) {
            Icon(icon, contentDescription = null, modifier = Modifier.size(21.dp))
            Spacer(Modifier.width(10.dp))
        }
        Text(
            label, modifier = Modifier.weight(1f, fill = bookAction),
            textAlign = if (bookAction) TextAlign.Start else TextAlign.Center,
        )
        Spacer(Modifier.width(10.dp))
        val end = if (icon == AppIcons.Check || icon == LoopIcons.Check) LoopIcons.ActionCheck else LoopIcons.ActionNext
        Icon(end, null, Modifier.size(19.dp))
    }
}

/** The quiet action below a primary sheet action keeps its height and has no fill. */
@Composable
fun LoopSecondaryAction(label: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    AppTextButton(
        onClick = onClick,
        modifier = modifier.appActionWidth().heightIn(min = AppButtonDefaults.height),
        colors = AppButtonDefaults.textColors(LocalLoopColors.current.key),
    ) {
        Text(
            label, fontSize = 16.sp, lineHeight = 22.sp, fontWeight = FontWeight(690),
            letterSpacing = (-0.42).sp, textAlign = TextAlign.Center,
        )
    }
}

@Composable
fun LoopActionKey(label: String, icon: ImageVector, enabled: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Column(
        modifier = modifier.clickable(enabled = enabled, role = Role.Button, onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Box(
            Modifier.size(47.dp).background(colors.soft, CircleShape).border(1.dp, colors.hair, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, null, Modifier.size(23.dp), if (enabled) colors.key else colors.muted)
        }
        Text(
            label, style = MaterialTheme.typography.labelLarge, fontSize = 13.sp, lineHeight = 16.sp,
            fontWeight = FontWeight(640), letterSpacing = (-0.25).sp,
            textAlign = TextAlign.Center, color = if (enabled) colors.onBackground else colors.muted,
        )
    }
}

@Composable
fun LoopSectionTitle(label: String, modifier: Modifier = Modifier) {
    Text(
        label, modifier.padding(horizontal = AppLayout.inset, vertical = 12.dp).semantics { heading() },
        style = MaterialTheme.typography.titleLarge, fontSize = 20.sp, fontWeight = FontWeight.Bold,
        color = LocalLoopColors.current.onBackground,
    )
}

/** One checkbox target, including the list name and position. The host owns the checked state. */
@Composable
fun LoopMembershipRow(
    label: String,
    supporting: String,
    checked: Boolean,
    onChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    horizontalInset: Dp = AppLayout.inset,
    leading: (@Composable () -> Unit)? = null,
) {
    val colors = LocalLoopColors.current
    Row(
        modifier.fillMaxWidth().toggleable(checked, role = Role.Checkbox, onValueChange = onChange)
            .heightIn(min = 52.dp).padding(horizontal = horizontalInset, vertical = AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        leading?.invoke()
        Column(Modifier.weight(1f)) {
            Text(
                label, color = if (checked) colors.action else colors.onBackground,
                style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight.Bold,
            )
            if (supporting.isNotBlank()) Text(supporting, color = colors.muted, style = MaterialTheme.typography.bodySmall)
        }
        LoopCheckMark(checked)
    }
}

@Composable
fun LoopProgress(fraction: Float, modifier: Modifier = Modifier, ink: Color? = null) {
    val colors = LocalLoopColors.current
    val progress = fraction.coerceIn(0f, 1f)
    // The reading card has a round position marker. Transfers and book details keep the slim tick.
    val markerWidth = if (ink != null) 14.dp else 6.dp
    val markerHeight = if (ink != null) 14.dp else 12.dp
    BoxWithConstraints(modifier.fillMaxWidth().height(markerHeight), contentAlignment = Alignment.CenterStart) {
        Box(
            Modifier.fillMaxWidth().height(if (ink != null) 6.dp else 5.dp).clip(CircleShape)
                .appProgressFill(progress, progressColor = ink ?: colors.action, trackColor = ink?.copy(alpha = 0.17f) ?: colors.hair),
        )
        val travel = (maxWidth - markerWidth).coerceAtLeast(0.dp)
        val marker = if (ink == null) travel * progress else (maxWidth * progress - markerWidth / 2).coerceIn(0.dp, travel)
        val rim = if (ink == null || colors.highContrast) colors.background else Color.White
        Box(
            Modifier.offset(x = marker)
                .size(markerWidth, markerHeight)
                .background(ink ?: colors.action, CircleShape)
                .border(if (ink == null) 1.dp else 2.dp, rim, CircleShape),
        )
    }
}

/** A short status heading for a single task in a sheet. */
@Composable
fun LoopStatusHeading(title: String, modifier: Modifier = Modifier) {
    Text(
        title, modifier.semantics { heading() }, color = LocalLoopColors.current.onBackground,
        style = LoopType.title.copy(fontSize = 32.sp, lineHeight = 35.sp),
    )
}
