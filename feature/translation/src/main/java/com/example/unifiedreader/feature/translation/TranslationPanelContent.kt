package com.example.unifiedreader.feature.translation

import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.draw.drawBehind
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType
import android.content.Context
import android.content.Intent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.background
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLinearProgress
import com.example.unifiedreader.ui.components.AppMenu
import com.example.unifiedreader.ui.components.AppMenuChoiceItem
import com.example.unifiedreader.ui.components.AppMenuHeading
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTonalButton
import com.example.unifiedreader.ui.components.appSkeletonPulse

/** What the card and the sheet do with your taps. */
internal class TranslationPanelActions(
    private val session: TranslationSession,
    private val service: TranslationService,
    val onClose: () -> Unit,
    val onOpenFull: (() -> Unit)?,
    val onAddDeepL: () -> Unit,
) {
    fun pickFrom(tag: String?) = session.pickFrom(tag)

    fun pickTo(tag: String) = session.pickTo(tag)

    fun swap() = session.swap()

    fun download() = session.download()

    fun retry() = session.retry()

    /** Translate with, from the card's chip; it holds for later cards too. */
    fun pickProvider(provider: TranslationProvider) = service.updatePreferences { it.copy(provider = provider) }

    /** The sheet is already full: no Open full there. */
    fun withoutOpenFull() = TranslationPanelActions(session, service, onClose, onOpenFull = null, onAddDeepL)
}

/** From, the swap, To, and on the card a close button: the row both surfaces start with. */
@Composable
internal fun TranslationLanguageRow(
    translation: TextSelectionTranslation,
    state: TranslationState,
    actions: TranslationPanelActions,
    showClose: Boolean,
    modifier: Modifier = Modifier,
    compact: Boolean = false,
) {
    Row(
        modifier = modifier.fillMaxWidth().clip(CircleShape).background(LocalLoopColors.current.raised),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        LanguagePill(
            modifier = Modifier.weight(1f),
            name = TranslationLanguages.displayName(translation.from),
            menuTitle = TranslationCopy.TranslateFrom,
            selected = translation.from,
            state = state,
            onPick = actions::pickFrom,
            code = translation.from.takeIf { compact },
            onPickBookLanguage = { actions.pickFrom(null) },
        )
        AppIconButton(onClick = actions::swap, enabled = translation.to != null) {
            Icon(AppIcons.SwapHoriz, contentDescription = TranslationCopy.Swap)
        }
        LanguagePill(
            modifier = Modifier.weight(1f),
            name = translation.to?.let(TranslationLanguages::displayName) ?: TranslationCopy.To,
            menuTitle = TranslationCopy.TranslateInto,
            selected = translation.to,
            state = state,
            onPick = { tag -> tag?.let(actions::pickTo) },
            code = translation.to?.takeIf { compact },
        )
        if (showClose) {
            AppIconButton(onClick = actions.onClose) {
                Icon(AppIcons.Close, contentDescription = TranslationCopy.Close)
            }
        }
    }
}

@Composable
private fun LanguagePill(
    name: String,
    menuTitle: String,
    selected: String?,
    state: TranslationState,
    onPick: (String?) -> Unit,
    modifier: Modifier = Modifier,
    onPickBookLanguage: (() -> Unit)? = null,
    // Shown for the name where the name has no room.
    code: String? = null,
) {
    var open by remember { mutableStateOf(false) }
    Box(modifier) {
        if (code != null) {
            AppTextButton(onClick = { open = true }, modifier = Modifier.fillMaxWidth().semantics { contentDescription = name }) {
                Text(code.uppercase(), Modifier.clearAndSetSemantics {}, style = MaterialTheme.typography.labelLarge, maxLines = 1)
            }
        } else {
            AppTextButton(onClick = { open = true }, modifier = Modifier.fillMaxWidth()) {
                Text(name, modifier = Modifier.weight(1f, fill = false), style = MaterialTheme.typography.labelLarge)
                Spacer(modifier = Modifier.width(4.dp))
                Icon(AppIcons.KeyboardArrowDown, contentDescription = null, modifier = Modifier.size(18.dp))
            }
        }
        TranslationLanguageMenu(
            expanded = open,
            title = menuTitle,
            selected = selected,
            state = state,
            onPick = { tag ->
                open = false
                onPick(tag)
            },
            onDismissRequest = { open = false },
            immersive = true,
            onPickBookLanguage = onPickBookLanguage?.let { pick ->
                {
                    open = false
                    pick()
                }
            },
        )
    }
}

/** The middle of the card or the sheet: what this moment of the translation shows. */
@Composable
internal fun TranslationPhaseBody(
    translation: TextSelectionTranslation,
    asSheet: Boolean,
    actions: TranslationPanelActions,
) {
    val selection = translation.selection
    when (val phase = translation.phase) {
        TranslationPhase.PickLanguage -> BodyText(TranslationCopy.PickTo)

        is TranslationPhase.NeedsDownload -> {
            val names = phase.languages.map(TranslationLanguages::displayName)
            SelectionPreview(selection.text)
            Title(TranslationCopy.downloadTitle(names))
            BodyText(TranslationCopy.downloadBody(names.size))
            if (!asSheet) ButtonRow {
                AppTextButton(onClick = actions.onClose) { Text(TranslationCopy.NotNow) }
                AppButton(onClick = actions::download) { Text(TranslationCopy.Download) }
            }
        }

        is TranslationPhase.Downloading -> {
            Title(TranslationCopy.gettingReady(phase.languages.map(TranslationLanguages::displayName)))
            AppLinearProgress(modifier = Modifier.fillMaxWidth())
            BodyText(TranslationCopy.KeepReading)
            ButtonRow { AppTextButton(onClick = actions.onClose) { Text(TranslationCopy.Hide) } }
        }

        TranslationPhase.Translating -> {
            if (asSheet) SelectedText(selection.text) else Caption(selection.text.trim(), maxLines = CardSourceLines)
            SkeletonLine(fraction = 0.6f, height = 26)
            SkeletonLine(fraction = 0.9f, height = 14)
            SkeletonLine(fraction = 0.7f, height = 14)
        }

        is TranslationPhase.Done -> DoneBody(translation, phase, asSheet)

        is TranslationPhase.Failed -> {
            SelectionPreview(selection.text)
            Title(TranslationCopy.CouldntTranslate)
            BodyText(
                when (phase.reason) {
                    TranslationFailure.Download -> TranslationCopy.DownloadFailed
                    TranslationFailure.Translate -> TranslationCopy.TranslateFailed
                    TranslationFailure.DeepL -> TranslationCopy.DeepLFailedTranslate
                },
            )
            if (!asSheet) ButtonRow {
                AppTextButton(onClick = actions.onClose) { Text(TranslationCopy.Close) }
                AppButton(onClick = actions::retry) { Text(TranslationCopy.TryAgain) }
            }
        }
    }
}

/** "Translated on this device" with Copy and, on the card, Open full. */
@Composable
internal fun TranslationCardFooter(
    translation: TextSelectionTranslation,
    state: TranslationState,
    actions: TranslationPanelActions,
    compact: Boolean = false,
) {
    val done = translation.phase as? TranslationPhase.Done
    val clipboard = LocalClipboardManager.current
    // The chip shows on a failure too: switching to the tablet is the way out of DeepL's.
    if (done == null && translation.phase !is TranslationPhase.Failed) return
    FlowRow(Modifier.fillMaxWidth(), itemVerticalAlignment = Alignment.CenterVertically) {
        ProviderControl(translation, state, actions, compact = compact)
        if (done == null) return@FlowRow
        if (!compact) Spacer(modifier = Modifier.weight(1f))
        AppTextButton(onClick = { clipboard.setText(AnnotatedString(done.translation)) }) { Text(TranslationCopy.Copy) }
        actions.onOpenFull?.let { open -> AppTextButton(onClick = open) { Text(TranslationCopy.OpenFull) } }
    }
}

@Composable
internal fun TranslationSheetFooter(
    translation: TextSelectionTranslation,
    state: TranslationState,
    actions: TranslationPanelActions,
) {
    val done = translation.phase as? TranslationPhase.Done
    val clipboard = LocalClipboardManager.current
    val context = LocalContext.current
    val download = translation.phase is TranslationPhase.NeedsDownload
    val retry = translation.phase is TranslationPhase.Failed
    val open = { context.openInAnotherApp(translation.selection.text) }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        if (download || retry) {
            // The answer to the question above comes first; another service or app is the way round it.
            if (download) {
                LoopPrimaryAction(TranslationCopy.Download, AppIcons.Download, actions::download)
            } else {
                LoopPrimaryAction(TranslationCopy.TryAgain, AppIcons.Refresh, actions::retry)
            }
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                ProviderControl(translation, state, actions)
                Spacer(Modifier.weight(1f))
                AppTextButton(onClick = open) { Text(TranslationCopy.OpenIn) }
            }
        } else {
            ProviderControl(translation, state, actions, asRow = true)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                AppButton(
                    onClick = { done?.let { clipboard.setText(AnnotatedString(it.translation)) } },
                    enabled = done != null,
                    modifier = Modifier.weight(1f),
                ) { Text(TranslationCopy.Copy) }
                AppTonalButton(onClick = open, modifier = Modifier.weight(1f)) { Text(TranslationCopy.OpenIn) }
            }
        }
    }
}

/** Hands the text to any app that translates selected text (Google Translate, the system's own). */
internal fun Context.openInAnotherApp(text: String) {
    val intent = Intent(Intent.ACTION_PROCESS_TEXT)
        .setType("text/plain")
        .putExtra(Intent.EXTRA_PROCESS_TEXT, text)
        .putExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, true)
    runCatching { startActivity(Intent.createChooser(intent, TranslationCopy.OpenIn).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

/**
 * Who translated, as a chip: DeepL or This tablet. Its menu is Settings' Translate with, so a
 * pick holds for later cards; before a DeepL key it offers Add DeepL… instead.
 */
@Composable
private fun ProviderControl(
    translation: TextSelectionTranslation,
    state: TranslationState,
    actions: TranslationPanelActions,
    asRow: Boolean = false,
    compact: Boolean = false,
) {
    var open by remember { mutableStateOf(false) }
    val shown = (translation.phase as? TranslationPhase.Done)?.by ?: state.provider
    Box {
        val name = if (shown == TranslationProvider.DeepL) TranslationCopy.DeepL else TranslationCopy.ThisTablet
        if (asRow) {
            AppSettingsRow(title = TranslationCopy.TranslateWith, supporting = name, onClick = { open = true }, horizontalInset = 0.dp)
        } else {
            AppTonalButton(onClick = { open = true }) {
                Icon(
                    if (shown == TranslationProvider.DeepL) AppIcons.Public else AppIcons.TabletAndroid,
                    contentDescription = name.takeIf { compact },
                    modifier = Modifier.size(16.dp),
                )
                Spacer(modifier = Modifier.width(6.dp))
                if (!compact) {
                    Text(name, style = MaterialTheme.typography.labelMedium)
                    Spacer(modifier = Modifier.width(2.dp))
                }
                Icon(AppIcons.KeyboardArrowDown, contentDescription = null, modifier = Modifier.size(16.dp))
            }
        }
        AppMenu(expanded = open, onDismissRequest = { open = false }) {
            AppMenuHeading(TranslationCopy.TranslateWith)
            if (state.deepL.hasKey) {
                AppMenuChoiceItem(
                    text = TranslationCopy.DeepL,
                    selected = state.provider == TranslationProvider.DeepL,
                    onClick = {
                        open = false
                        actions.pickProvider(TranslationProvider.DeepL)
                    },
                )
            } else {
                // A choice row, unticked, so it lines up with This tablet under it.
                AppMenuChoiceItem(
                    text = TranslationCopy.AddDeepL,
                    selected = false,
                    onClick = {
                        open = false
                        actions.onAddDeepL()
                    },
                )
            }
            AppMenuChoiceItem(
                text = TranslationCopy.ThisTablet,
                selected = state.provider == TranslationProvider.Device,
                onClick = {
                    open = false
                    actions.pickProvider(TranslationProvider.Device)
                },
            )
        }
    }
}

/** Under a translation the tablet made because DeepL couldn't: why. */
@Composable
private fun FellBack(phase: TranslationPhase.Done, translation: TextSelectionTranslation) {
    val failure = phase.fallback ?: return
    val to = translation.to ?: return
    Caption(TranslationCopy.fellBack(failure, translation.from, to))
}


@Composable
private fun Title(text: String) {
    Text(
        text, style = LoopType.title.copy(fontSize = 26.sp, lineHeight = 30.sp),
        modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center,
    )
}

@Composable
private fun BodyText(text: String) {
    Text(
        text, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center,
    )
}

@Composable
private fun Caption(text: String, maxLines: Int = Int.MAX_VALUE) {
    Text(
        text,
        style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        maxLines = maxLines,
        overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
    )
}

/** A finished translation: a passage in the sheet as text, a word (or the card) as a headword with its sentence. */
@Composable
private fun DoneBody(translation: TextSelectionTranslation, phase: TranslationPhase.Done, asSheet: Boolean) {
    val selection = translation.selection
    // One column, spaced as the card's and the sheet's own, so the body emits one piece.
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        if (asSheet && !selection.isShort) {
            SelectedText(selection.text)
            AppDivider()
            Caption(TranslationLanguages.displayName(checkNotNull(translation.to)))
            Text(phase.translation, style = LoopType.synopsis)
            FellBack(phase, translation)
        } else {
            SelectionPreview(selection.text)
            Text(
                phase.translation,
                color = if (selection.isShort) LocalLoopColors.current.action else LocalLoopColors.current.onBackground,
                // A passage in the card, picked by dragging the handles, reads as text, not a headword.
                style = if (selection.isShort) {
                    LoopType.title
                } else {
                    LoopType.synopsis
                },
            )
            FellBack(phase, translation)
            phase.sentence?.let { sentence ->
                AppDivider()
                Text(TranslationCopy.InThisSentence, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                if (asSheet) Caption(selection.sentence.orEmpty())
                TranslationContext(sentence)
            }
        }
    }
}

/** The card shows the start of a passage; the sheet shows all of it. */
private const val CardSourceLines = 2

@Composable
private fun SelectedText(text: String) {
    Caption(TranslationCopy.Selected)
    SelectionPreview(text, maxLines = Int.MAX_VALUE)
}

@Composable
private fun SelectionPreview(text: String, maxLines: Int = CardSourceLines) {
    Text(
        text.trim(), style = LoopType.synopsis, color = LocalLoopColors.current.muted,
        maxLines = maxLines, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
    )
}

@Composable
private fun TranslationContext(sentence: String) {
    val edge = LocalLoopColors.current.edge
    Text(
        sentence, style = LoopType.synopsis,
        modifier = Modifier.drawBehind {
            val width = LoopLayout.segmentInset.toPx()
            val x = if (layoutDirection == androidx.compose.ui.unit.LayoutDirection.Ltr) width / 2 else size.width - width / 2
            drawLine(edge, androidx.compose.ui.geometry.Offset(x, 0f), androidx.compose.ui.geometry.Offset(x, size.height), width)
        }.padding(start = AppLayout.inset),
    )
}

@Composable
private fun ButtonRow(content: @Composable () -> Unit) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End)) { content() }
}

@Composable
private fun SkeletonLine(fraction: Float, height: Int) {
    Box(
        modifier = Modifier
            .fillMaxWidth(fraction)
            .height(height.dp)
            .clip(MaterialTheme.shapes.small)
            .appSkeletonPulse()
            .background(MaterialTheme.colorScheme.surfaceContainerHighest),
    )
}
