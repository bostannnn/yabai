package com.example.unifiedreader.feature.reader.core

import android.app.Activity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LoopReaderDefaults
import com.example.unifiedreader.ui.components.appSystemBars

enum class ReaderChrome {
    Immersive,
    Standard,
}

/** Reader panels reuse the current book's artwork without depending on the library module. */
val LocalReaderCover = staticCompositionLocalOf<(@Composable (Modifier) -> Unit)?> { null }

private fun readerCover(
    item: ReadableItem,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
): (@Composable (Modifier) -> Unit)? = if (cover == null) null else {
    { modifier -> cover(item, modifier) }
}

data class ReaderNavigationActions(
    val onRequestNextInSeries: () -> Unit = {},
    val onRequestCompletion: () -> Unit = {},
    val currentOpenMode: ReaderOpenMode = ReaderOpenMode.Default,
    val readerWorkCoordinator: ReaderWorkCoordinator? = null,
    val onChooseFile: (() -> Unit)? = null,
    /** Opens the sign-in of the server this book is on. */
    val onReconnect: (() -> Unit)? = null,
)

interface ReaderScreenFactory {
    fun supports(item: ReadableItem): Boolean

    val chrome: ReaderChrome

    @Composable
    fun Content(
        item: ReadableItem,
        onBack: () -> Unit,
        navigationActions: ReaderNavigationActions,
    )
}

/**
 * Shows [item] in the reader that takes its format. Until the book's first page is there the
 * opening state covers it (the [cover], title and author), and when it can't open, or no reader
 * takes the format, the error screen does; [downloadAgain] offers a fresh download for a server
 * book whose download is broken.
 */
@Composable
fun ReaderHost(
    item: ReadableItem,
    factories: List<ReaderScreenFactory>,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    navigationActions: ReaderNavigationActions = ReaderNavigationActions(),
    readerWorkCoordinator: ReaderWorkCoordinator? = null,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)? = null,
    downloadAgain: ReaderDownloadAgain? = null,
    stage: ReaderStage? = null,
) {
    val factory = factories.firstOrNull { it.supports(item) }
    val chrome = factory?.chrome ?: ReaderChrome.Immersive
    ReaderWindowEffect(isImmersive = chrome == ReaderChrome.Immersive)
    ReaderWorkEffect(
        item = item,
        readerWorkCoordinator = readerWorkCoordinator,
    )
    val coordinatedNavigationActions = navigationActions.copy(
        readerWorkCoordinator = readerWorkCoordinator,
    )
    val opening = rememberOpening(item, factory, stage)
    CompositionLocalProvider(LocalReaderStage provides stage) {
        Box(modifier = modifier.fillMaxSize()) {
            val currentCover = remember(item, cover) { readerCover(item, cover) }
            CompositionLocalProvider(LocalReaderOpening provides opening, LocalReaderCover provides currentCover) {
                when {
                    factory == null -> Unit
                    chrome == ReaderChrome.Immersive -> factory.Content(
                        item = item,
                        onBack = onBack,
                        navigationActions = coordinatedNavigationActions,
                    )
                    else -> Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .windowInsetsPadding(WindowInsets.appSystemBars),
                    ) {
                        ReaderHeader(
                            title = item.title,
                            subtitle = null,
                            onBack = onBack,
                            modifier = Modifier.padding(horizontal = LoopReaderDefaults.barMargin),
                        ) {}
                        factory.Content(
                            item = item,
                            onBack = onBack,
                            navigationActions = coordinatedNavigationActions,
                        )
                    }
                }
            }
            ReaderOpeningLayer(
                state = opening,
                item = item,
                cover = cover,
                downloadAgain = downloadAgain,
                navigationActions = navigationActions,
                onBack = onBack,
            )
        }
    }
}

@Composable
private fun rememberOpening(item: ReadableItem, factory: ReaderScreenFactory?, stage: ReaderStage?): ReaderOpeningState {
    val opening = remember(item.id, factory) {
        ReaderOpeningState(
            initialStatus = if (factory == null) {
                ReaderOpenStatus.Failed(ReaderOpenFailure.Unsupported(item.format))
            } else {
                ReaderOpenStatus.Opening(ReaderOpeningStep.Opening)
            },
        )
    }

    DisposableEffect(stage, opening) {
        stage?.opening = opening
        onDispose { if (stage?.opening === opening) stage.opening = null }
    }
    return opening
}

@Composable
private fun ReaderWorkEffect(
    item: ReadableItem,
    readerWorkCoordinator: ReaderWorkCoordinator?,
) {
    DisposableEffect(readerWorkCoordinator, item.id) {
        val lease = readerWorkCoordinator?.beginReaderSession(item.id)
        onDispose {
            lease?.close()
        }
    }
}

/**
 * Hides the system bars while an immersive reader is open. They come back as soon as the reader
 * starts to leave ([LocalAppScreenLeaving]: Back, or a back gesture let go), so they slide in with
 * the change to the library instead of after it. The window stays edge to edge throughout; the
 * library is laid out for the bars even while they are hidden ([appSystemBars]), so it doesn't
 * move when they return.
 */
@Composable
private fun ReaderWindowEffect(
    isImmersive: Boolean,
) {
    val view = LocalView.current
    val activity = view.context.findContextAncestor<Activity>() ?: return
    val hideBars = isImmersive && !LocalAppScreenLeaving.current
    val controller = remember(activity, view) { WindowInsetsControllerCompat(activity.window, view) }

    DisposableEffect(controller) {
        controller.systemBarsBehavior =
            WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        onDispose {
            controller.show(WindowInsetsCompat.Type.systemBars())
        }
    }
    LaunchedEffect(controller, hideBars) {
        if (hideBars) {
            controller.hide(WindowInsetsCompat.Type.systemBars())
        } else {
            controller.show(WindowInsetsCompat.Type.systemBars())
        }
    }
}
