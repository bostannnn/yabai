package com.example.unifiedreader

import android.animation.ValueAnimator
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.GraphicsContext
import androidx.compose.ui.platform.LocalGraphicsContext
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isComicReaderFormat
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibraryFilmCover
import com.example.unifiedreader.feature.library.rememberLibraryCoverTones
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode
import com.example.unifiedreader.feature.reader.core.ReaderStage
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.ui.components.AppBookFilm
import com.example.unifiedreader.ui.components.AppBookFilmBook
import com.example.unifiedreader.ui.components.AppBookFilmStage
import com.example.unifiedreader.ui.components.AppBookPlaces
import com.example.unifiedreader.ui.components.AppScreenFilm
import com.example.unifiedreader.ui.components.BookFilmEnabled
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.ReaderPageColors

@Composable
internal fun rememberReaderBookFilm(viewModel: AppViewModel): ReaderBookFilm {
    val graphics = LocalGraphicsContext.current
    val scheme = MaterialTheme.colorScheme
    val paper by rememberUpdatedState(ReaderPageColors(scheme.background, scheme.onBackground, scheme.outline, scheme.surfaceContainerHigh))
    val contrast by rememberUpdatedState(LocalLoopColors.current.highContrast)
    val host = remember(viewModel, graphics) {
        ReaderBookFilm(
            graphics = graphics,
            enabled = { BookFilmEnabled && !contrast && ValueAnimator.areAnimatorsEnabled() },
            describe = {
                viewModel.uiState.selectedItem?.let { item ->
                    val comic = item.format.isComicReaderFormat()
                    val rtl = comic && (viewModel.seriesReadingDirectionFor(item)
                        ?: viewModel.comicReaderPreferencesStore.loadReadingDirection(item)) == ComicReadingDirection.RTL
                    AppBookFilmBook(
                        id = item.id,
                        thin = item.format != FormatType.EPUB,
                        rightToLeft = rtl,
                        firstPage = viewModel.uiState.opensOnFirstPage(item),
                        tones = loopCoverTones(null),
                        paper = paper,
                    )
                }
            },
            coverUrl = viewModel::coverImageUrlFor,
            load = viewModel::ensureCoverCached,
            navigate = { item ->
                if (item == null) viewModel.onBackPressed() else viewModel.onListItemSelected(item, viewModel.uiState.readerListContext)
            },
        )
    }
    DisposableEffect(host) { onDispose { host.forget() } }
    val state = viewModel.uiState
    if (state.activeReader != null || state.readerOpenIssue != null) SideEffect { host.reopening = null }
    return host
}

private fun AppUiState.opensOnFirstPage(item: ReadableItem): Boolean =
    selectedReaderOpenMode == ReaderOpenMode.StartFromBeginning || (progressByItemId[item.id]?.currentPage ?: 0) <= 1

internal class ReaderBookFilm(
    private val graphics: GraphicsContext,
    private val enabled: () -> Boolean,
    private val describe: () -> AppBookFilmBook?,
    private val coverUrl: (ReadableItem, LibraryCoverImageVariant) -> String?,
    private val load: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    private val navigate: (ReadableItem?) -> Unit,
) : AppScreenFilm<AppRootScreen> {
    val places = AppBookPlaces()
    private var film by mutableStateOf<AppBookFilm?>(null)
    var reopening by mutableStateOf<ReadableItem?>(null)

    override fun plays(from: AppRootScreen, to: AppRootScreen): Boolean {
        val allowed = enabled()
        val closing = from is AppRootScreen.Reader && from.itemId == film?.book?.id
        if (allowed && closing && to == AppRootScreen.Shell) return true
        val leavingShelf = from == AppRootScreen.Shell && film?.isRunning != true
        forget()
        return allowed && leavingShelf && to is AppRootScreen.Reader && start(to.itemId)
    }

    private fun start(id: String): Boolean {
        val place = places.placeToLeave(id)
        val box = place?.bounds()
        val book = if (box == null) null else describe()?.takeIf { it.id == id }
        if (place == null || box == null || book == null) return false
        film = AppBookFilm(book, places, graphics, place.kind, box).also { it.lift(place) }
        return true
    }

    override suspend fun play(to: AppRootScreen) {
        val current = film ?: return
        if (to == AppRootScreen.Shell) current.close() else current.open()
    }

    override fun pull(to: AppRootScreen, share: Float) {
        if (to == AppRootScreen.Shell) film?.pull(share)
    }

    fun back() {
        reopening = null
        navigate(null)
    }

    fun forget() {
        film?.release()
        film = null
    }

    @Composable
    fun Stage(item: ReadableItem, modifier: Modifier = Modifier, reader: @Composable (ReaderStage) -> Unit) {
        val current = film?.takeIf { it.book.id == item.id }
        val stage = remember(current, item.id) { ReaderStage { current?.isRunning == true } }
        val opening = stage.opening
        val book = if (current != null && current.isRunning) {
            current.book.copy(
                tones = rememberLibraryCoverTones(item, coverUrl),
                paper = opening?.colors ?: current.book.paper,
            )
        } else null
        AppBookFilmStage(
            film = current,
            book = book,
            modifier = modifier,
            pages = opening?.pages ?: 1,
            onFirstPage = opening?.isFirstPage == true,
            title = item.libraryPrimaryText(),
            author = item.librarySecondaryText(),
            cover = { jacket -> LibraryFilmCover(item, coverUrl, load, jacket) },
            onReopen = {
                // A server may sync before selecting the same book again. Keep its reader mounted.
                reopening = item
                navigate(item)
            },
        ) { reader(stage) }
    }
}
