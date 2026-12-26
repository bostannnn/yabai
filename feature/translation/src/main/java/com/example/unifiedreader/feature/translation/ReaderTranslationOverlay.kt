package com.example.unifiedreader.feature.translation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.movableContentOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.ui.components.AppAnchoredCard
import com.example.unifiedreader.ui.components.AppAnchoredCardClearance
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader

/** A reader's translation: one session per open book, kept across selections. */
@Composable
fun rememberTranslationSession(service: TranslationService): TranslationSession {
    val scope = rememberCoroutineScope()
    val session = remember(service) { TranslationSession(service, scope) }
    LaunchedEffect(service) { service.startPreferences() }
    DisposableEffect(session) { onDispose(session::close) }
    return session
}

/**
 * The card or the sheet over a book. One to three words open the card at the words; longer
 * selections, and Open full, open the sheet at the end edge. Place it in a full-size slot whose
 * coordinates the selection's bounds are in.
 */
@Composable
fun ReaderTranslationOverlay(
    session: TranslationSession,
    service: TranslationService,
    modifier: Modifier = Modifier,
) {
    val current by session.current.collectAsStateWithLifecycle()
    val state by service.state.collectAsStateWithLifecycle()
    var expanded by rememberSaveable { mutableStateOf(false) }
    var addingDeepL by remember { mutableStateOf(false) }
    val account = service.deepL
    val translation = current
    // A new selection starts small again; Open full only applies to the one it was pressed on.
    LaunchedEffect(translation?.selection) { expanded = false }
    val actions = TranslationPanelActions(
        session = session,
        service = service,
        onClose = {
            expanded = false
            session.close()
        },
        onOpenFull = { expanded = true },
        onAddDeepL = { addingDeepL = true },
    )
    TranslationSurface(translation, state, actions, expanded, modifier, onCollapse = { expanded = false }) {
        if (addingDeepL && account != null) {
            DeepLKeyDialog(account = account, hasKey = state.deepL.hasKey, onDismissRequest = { addingDeepL = false })
        }
    }
}

@Composable
internal fun TranslationSurface(
    translation: TextSelectionTranslation?,
    state: TranslationState,
    actions: TranslationPanelActions,
    expanded: Boolean,
    modifier: Modifier = Modifier,
    onCollapse: (() -> Unit)? = null,
    keyDialog: @Composable () -> Unit = {},
) {
    val latestKeyDialog by rememberUpdatedState(keyDialog)
    val showKeyDialog = remember { movableContentOf { latestKeyDialog() } }
    val asCard = translation != null && !expanded &&
        (translation.selection.isShort || translation.selection.followsSelection)
    // The selection's bounds come in window pixels; the card is placed in this slot's.
    var origin by remember { mutableStateOf(Offset.Zero) }
    Box(modifier.fillMaxSize().onGloballyPositioned { origin = it.positionInWindow() }) {
        if (translation != null && asCard) {
            TranslationCard(translation, state, actions, origin)
        }
        if (translation == null || asCard) {
            showKeyDialog()
            return@Box
        }
        AppAdaptiveSheet(
            onDismissRequest = actions.onClose,
            options = AppSheetOptions(immersive = true),
        ) {
            // Present inside the full translation sheet so both use its single backdrop.
            showKeyDialog()
            val shown = translation
            AppPanelHeader(
                title = TranslationCopy.Translation,
                onBack = onCollapse.takeIf { expanded },
                onClose = { dismiss() },
                prominent = true,
            )
            Column(
                modifier = Modifier
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = AppLayout.inset),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                TranslationLanguageRow(
                    shown, state, actions.withoutOpenFull(), showClose = false,
                    modifier = Modifier.padding(bottom = AppLayout.headingGap),
                )
                TranslationPhaseBody(shown, asSheet = true, actions = actions)
            }
            Column(modifier = Modifier.fillMaxWidth().padding(AppLayout.inset)) {
                TranslationSheetFooter(shown, state, actions)
            }
        }
    }
}

/** The card at the selected words: languages, the translation (scrolling when long), the footer. */
@Composable
private fun TranslationCard(
    translation: TextSelectionTranslation,
    state: TranslationState,
    actions: TranslationPanelActions,
    origin: Offset,
    modifier: Modifier = Modifier,
) {
    AppAnchoredCard(
        anchor = translation.selection.bounds?.translate(-origin),
        onDismissRequest = actions.onClose,
        modifier = modifier,
        // A card that follows the selection leaves the page its touches: a handle missed by a
        // little, or a long press on another word, must reach the text, not close the card.
        // Tapping the page clears the selection, which closes the card.
        dismissOnOutsideTap = !translation.selection.followsSelection,
        clearance = if (translation.selection.followsSelection) SelectionClearance else AppAnchoredCardClearance(),
    ) {
        BoxWithConstraints {
            // Beside a word on a small phone, or with large text, the languages go by their codes.
            val compact = maxWidth < CardFullWidth * LocalDensity.current.fontScale
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                TranslationLanguageRow(translation, state, actions, showClose = true, compact = compact)
                // The controls take their height first; the text scrolls in what is left of the card.
                Column(
                    modifier = Modifier.weight(1f, fill = false).heightIn(max = CardBodyMaxHeight).verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    TranslationPhaseBody(translation, asSheet = false, actions = actions)
                }
                TranslationCardFooter(translation, state, actions, compact)
            }
        }
    }
}

/** The handles hang under the selected words, the system's Copy toolbar sits over them. */
private val SelectionClearance = AppAnchoredCardClearance(above = 56.dp, below = 24.dp, beside = 24.dp)

/** A passage in the card scrolls past this; Open full shows it in the sheet. */
private val CardBodyMaxHeight = 320.dp

/** Room inside the card for two languages by name and the row of buttons, at the default text size. */
private val CardFullWidth = 240.dp
