package com.example.unifiedreader.feature.reader.epub

import android.animation.ValueAnimator
import android.content.res.Configuration
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.fragment.app.FragmentActivity
import androidx.fragment.app.FragmentContainerView
import androidx.lifecycle.lifecycleScope
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderOverlayState
import com.example.unifiedreader.feature.reader.core.ReaderTapSide
import com.example.unifiedreader.feature.reader.core.ReaderTapZoneMaxWidth
import com.example.unifiedreader.feature.reader.core.readerTapSide
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTapTurner
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTarget
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.feature.reader.core.curl.isPageCurlShaderSupported
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.readium.r2.navigator.HyperlinkNavigator
import org.readium.r2.navigator.epub.EpubDefaults
import org.readium.r2.navigator.epub.EpubNavigatorFactory
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.readium.r2.navigator.input.InputListener
import org.readium.r2.navigator.input.TapEvent
import org.readium.r2.shared.ExperimentalReadiumApi
import org.readium.r2.shared.publication.Link
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.publication.Publication
import org.readium.r2.shared.publication.ReadingProgression
import org.readium.r2.shared.publication.epub.EpubLayout
import org.readium.r2.shared.publication.presentation.presentation
import org.readium.r2.shared.publication.services.locateProgression
import org.readium.r2.shared.util.AbsoluteUrl
import org.readium.r2.shared.util.Url

@Composable
@OptIn(ExperimentalReadiumApi::class)
internal fun ReadiumEpubNavigatorHost(
    activity: FragmentActivity,
    item: ReadableItem,
    publication: Publication,
    initialLocator: Locator?,
    preferences: EpubReaderPreferences,
    previewOpen: Boolean,
    // The last argument: whether the reader sees the end of the book (isEpubBookEnd).
    onLocationChanged: (Locator, EpubResourcePage, Boolean) -> Unit,
    overlayState: ReaderOverlayState,
    bookProgress: EpubBookProgress,
    onEndNavigationRequested: () -> Unit,
    onFootnoteActivated: (EpubFootnoteContent) -> Unit,
    translation: EpubSelectionTranslation?,
    navigationRequest: EpubNavigationRequest?,
    onNavigationRequestConsumed: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val containerId = remember(item.id) { View.generateViewId() }
    val fragmentTag = remember(item.id) { "readium-epub-${item.id}" }
    val configuration = LocalConfiguration.current
    val latestOnLocationChanged = rememberUpdatedState(onLocationChanged)
    val currentOverlay = rememberUpdatedState(overlayState)
    val latestOnEndNavigationRequested = rememberUpdatedState(onEndNavigationRequested)
    val latestOnFootnoteActivated = rememberUpdatedState(onFootnoteActivated)
    val footnoteNavigationScope = rememberCoroutineScope()
    val latestTranslation = rememberUpdatedState(translation)
    val highlights = LocalEpubHighlights.current
    BindHighlightLocators(highlights, publication, bookProgress)
    val latestProgress = rememberUpdatedState(bookProgress)
    val attachedNavigator = remember(publication) { mutableStateOf<EpubNavigatorFragment?>(null) }
    val isLandscape = remember(
        configuration.orientation,
        configuration.screenWidthDp,
        configuration.screenHeightDp,
    ) {
        when (configuration.orientation) {
            Configuration.ORIENTATION_LANDSCAPE -> true
            Configuration.ORIENTATION_PORTRAIT -> false
            else -> configuration.screenWidthDp > configuration.screenHeightDp
        }
    }
    val viewportSpacing = currentEpubViewportSpacing(isLandscape)
    val continuous = remember(publication, preferences.layoutMode) {
        if (publication.isEpubContinuousScroll(preferences.layoutMode)) EpubContinuousReader(publication) else null
    }
    LaunchedEffect(continuous, bookProgress) {
        continuous?.progress = bookProgress
    }
    val viewportVerticalInsetPx = if (continuous != null) 0 else with(LocalDensity.current) {
        val extra = if (viewportSpacing.containerInset >= 56.dp &&
            publication.metadata.presentation.layout != EpubLayout.FIXED
        ) 28.dp else 0.dp
        (viewportSpacing.containerInset + extra).roundToPx()
    }
    val spreadSideStrip = publication.epubSpreadSideStrip(preferences)
    val sideStripPx = with(LocalDensity.current) { spreadSideStrip.roundToPx() }
    val latestSideStripPx = rememberUpdatedState(sideStripPx)
    // Readium's own gutter is fixed when the navigator is made, so a spread gains or loses its margins with a new one.
    val usesSpreadMargins = spreadSideStrip > 0.dp
    val pageTaps = remember(publication) { EpubPageTaps() }
    val textScale = preferences.fontSize.takeIf { preferences.typographyMode == EpubTypographyMode.Custom } ?: 1.0
    val latestTextScale = rememberUpdatedState(textScale)
    val fragmentManager = activity.supportFragmentManager
    // The strips around the text and the view behind Readium's page: one colour with the page.
    val surfaceBackground = preferences.theme.colors.page
    val resumePoint = remember(publication) { EpubNavigatorResumePoint() }
    val curlHost = remember(publication) { EpubPageCurlHost() }
    val reflowableSpread = publication.isEpubReflowableSpread(preferences.layoutMode)
    val rtl = publication.metadata.readingProgression == ReadingProgression.RTL
    val selectionFollower = remember(publication) {
        EpubSelectionFollower(
            scope = footnoteNavigationScope,
            navigator = { curlHost.navigator },
            bookLanguage = publication.metadata.languages.firstOrNull(),
            translation = { latestTranslation.value },
        )
    }
    val curlTapTurner = remember(publication) { PageCurlTapTurner() }
    val curlEnabled = preferences.pageTurnStyle == PageTurnStyle.Curl &&
        ValueAnimator.areAnimatorsEnabled() &&
        preferences.layoutMode != EpubReaderLayoutMode.Scroll &&
        publication.metadata.presentation.layout != EpubLayout.FIXED &&
        isPageCurlShaderSupported()
    val latestCurlEnabled = rememberUpdatedState(curlEnabled)
    val navigatorFactory = remember(publication, preferences.layoutMode) {
        EpubNavigatorFactory(
            publication = publication,
            configuration = EpubNavigatorFactory.Configuration(
                defaults = EpubDefaults(
                    scroll = preferences.layoutMode == EpubReaderLayoutMode.Scroll,
                    publisherStyles = false,
                ),
            ),
        )
    }

    EpubPageCurlLayer(
        host = curlHost,
        enabled = curlEnabled,
        twoPageSpread = preferences.layoutMode == EpubReaderLayoutMode.DoublePage,
        rightToLeft = publication.metadata.readingProgression == ReadingProgression.RTL,
        backTint = preferences.theme.curlBack(),
        tapTurner = curlTapTurner,
        modifier = modifier.fillMaxSize(),
    ) {
        AndroidView(
            modifier = Modifier
                .fillMaxSize()
                .drawWithContent {
                    drawContent()
                    if (reflowableSpread && curlHost.showsTwoColumns == true) {
                        val ink = preferences.theme.colors.text.copy(alpha = 0.12f)
                        drawLine(ink, Offset(center.x, 0f), Offset(center.x, size.height), 1.dp.toPx())
                    }
                }
                .pointerInput(pageTaps) {
                    awaitEachGesture {
                        val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                        pageTaps.touchX = down.position.x
                    }
                }
                .observeEpubPageTouches(selectionFollower)
                .testTag(EpubReaderSurfaceTag),
            factory = { context ->
                EpubGestureFrame(context).apply {
                    curlHost.pageView = this
                    setBackgroundColor(surfaceBackground.toArgb())
                    layoutParams = FrameLayout.LayoutParams(
                        FrameLayout.LayoutParams.MATCH_PARENT,
                        FrameLayout.LayoutParams.MATCH_PARENT,
                        Gravity.CENTER,
                    )
                    addView(
                        FragmentContainerView(context).apply {
                            // Readium's WebView would otherwise render through Chromium's
                            // SurfaceControl overlay on Android 15+, outside our draw: the glass
                            // chrome had nothing to blur and flickered against the overlay. A
                            // hardware layer keeps the page inside our layer, where the glass can
                            // sample it. (Tablet, Android 16: page turn p50 8 ms, p90 10 ms.)
                            setLayerType(View.LAYER_TYPE_HARDWARE, null)

                            id = containerId
                            setBackgroundColor(surfaceBackground.toArgb())
                        },
                        epubNavigatorContainerLayoutParams(viewportVerticalInsetPx, sideStripPx),
                    )
                }
            },
            update = { container ->
                container.reader = continuous
                container.pairedSlide = {
                    !latestCurlEnabled.value && !curlHost.isSelectingText && curlHost.facingPages?.isPaired == true
                }
                container.onPairTurn = pageTaps::onTap
                container.onScrollStart = overlayState::hide
                container.endSwipe = {
                    epubEndSwipe(continuous != null, rtl).takeIf { curlHost.isAtBookEnd && !curlHost.isSelectingText }
                }
                container.onPastEnd = { latestOnEndNavigationRequested.value() }
                container.setBackgroundColor(surfaceBackground.toArgb())
                container.updateEpubNavigatorContainer(
                    verticalInsetPx = viewportVerticalInsetPx,
                    sideInsetPx = sideStripPx,
                    backgroundColor = surfaceBackground.toArgb(),
                )
                container.updateEpubStripTapListener(onTap = pageTaps::onTap)
            },
        )
    }

    DisposableEffect(
        fragmentManager,
        publication,
        navigatorFactory,
        containerId,
        fragmentTag,
        usesSpreadMargins,
        highlights,
    ) {
        var navigatorFragment: EpubNavigatorFragment? = null
        val highlightSelection = highlights?.let {
            EpubHighlightsSelection(footnoteNavigationScope, publication, it, { navigatorFragment }, { latestProgress.value })
        }
        val footnoteNavigationJobs = mutableSetOf<Job>()
        val isScrollMode = preferences.layoutMode == EpubReaderLayoutMode.Scroll
        val reflow = if (!isScrollMode && publication.metadata.presentation.layout != EpubLayout.FIXED) {
            EpubReflowPoint(resumePoint.startLocator(initialLocator))
        } else null
        val facing = if (reflowableSpread) EpubFacingPages(publication) else null
        curlHost.facingPages = facing
        var isAtBookEnd = false
        var bookEndCheckJob: Job? = null
        fun reportLocation(locator: Locator, page: EpubResourcePage, atBookEnd: Boolean) {
            isAtBookEnd = atBookEnd
            curlHost.onPageChanged(
                isAtBookStart = page.pageIndex == 0 && publication.readingOrderIndexOf(locator) == 0,
                isAtBookEnd = atBookEnd,
            )
            facing?.atResourceStart = page.pageIndex == 0
            val passage = reflow?.passage(locator)?.takeUnless { it == locator }
            latestOnLocationChanged.value(locator, page.copy(passage = passage), atBookEnd)
        }
        // A link with an anchor: its target shows as a note card when it is a note, and the page
        // turns to it otherwise. [endnoteLink] is set when the note lives in another file.
        fun openAnchorLink(link: Link, endnoteLink: Link?) {
            footnoteNavigationJobs.toList().forEach { job -> job.cancel() }
            footnoteNavigationJobs.clear()
            val job = footnoteNavigationScope.launch {
                val footnote = withContext(Dispatchers.IO) {
                    publication.extractEpubFootnoteOrNull(link = link)
                }
                val activeNavigator =
                    fragmentManager.findFragmentByTag(fragmentTag) as? EpubNavigatorFragment
                if (activeNavigator !== navigatorFragment || activeNavigator?.isAdded != true) {
                    return@launch
                }
                if (footnote != null) {
                    latestOnFootnoteActivated.value(footnote.copy(endnoteLink = endnoteLink))
                } else {
                    activeNavigator.go(link, animated = false)
                }
            }
            footnoteNavigationJobs += job
            job.invokeOnCompletion {
                footnoteNavigationJobs -= job
            }
        }
        // The file whose page last got the same-file link script (EpubSameFileLinks.kt).
        var sameFileLinksHref: Url? = null
        fun installSameFileLinks() {
            footnoteNavigationScope.launch {
                navigatorFragment?.evaluateJavascript(EpubSameFileLinksScript)
            }
        }
        val fragmentFactory = navigatorFactory.createFragmentFactory(
            initialLocator = resumePoint.startLocator(initialLocator),
            initialPreferences = preferences.toNavigatorPreferences(),
            listener = object : EpubNavigatorFragment.Listener {
                override fun onJumpToLocator(locator: Locator) {
                    continuous?.jump(locator)
                }

                override fun shouldFollowInternalLink(
                    link: Link,
                    context: HyperlinkNavigator.LinkContext?,
                ): Boolean {
                    val footnoteContext = context as? HyperlinkNavigator.FootnoteContext
                    // A note in another file of the book (a Notes chapter) can also be opened there.
                    val endnoteLink = link.takeIf { target ->
                        val here = navigatorFragment?.currentLocator?.value?.href ?: return@takeIf false
                        !isSameEpubResource(target.url(), here)
                    }
                    if (footnoteContext != null) {
                        latestOnFootnoteActivated.value(
                            EpubFootnoteContent(
                                body = htmlFootnoteToPlainText(footnoteContext.noteContent),
                                endnoteLink = endnoteLink,
                            ),
                        )
                        return false
                    }
                    if (link.url().fragment == null) return true
                    openAnchorLink(link, endnoteLink)
                    return false
                }

                override fun onExternalLinkActivated(url: AbsoluteUrl) {
                    activity.openEpubExternalLink(url.toString())
                }
            },
            paginationListener = object : EpubNavigatorFragment.PaginationListener {
                override fun onPageChanged(
                    pageIndex: Int,
                    totalPages: Int,
                    locator: Locator,
                ) {
                    val logicalPage = epubLogicalPageIndex(pageIndex, totalPages, rtl && !isScrollMode)
                    val target = reflow?.correction(locator, logicalPage, totalPages)
                    val correcting = target != null && navigatorFragment?.go(target, animated = false) == true
                    if (continuous?.enabled == true || correcting) return
                    bookEndCheckJob?.cancel()
                    facing?.clear()
                    if (locator.href != sameFileLinksHref) {
                        sameFileLinksHref = locator.href
                        installSameFileLinks()
                    }
                    val isLastResource = publication.readingOrderIndexOf(locator) == publication.readingOrder.lastIndex
                    val checksScrollEnd = isScrollMode && isLastResource
                    // A resource's last spread can end on Readium's blank column, and a low window shows one column.
                    val checksBlankColumn = reflowableSpread && (logicalPage >= totalPages - 1 || curlHost.showsTwoColumns != true)
                    if (!checksScrollEnd && !checksBlankColumn) {
                        reportLocation(
                            locator = locator,
                            page = EpubResourcePage(pageIndex = logicalPage, totalPages = totalPages),
                            atBookEnd = isEpubBookEnd(isLastResource, isScrollMode, logicalPage, totalPages, null),
                        )
                        return
                    }
                    bookEndCheckJob = footnoteNavigationScope.launch {
                        val scrolledToEnd = if (checksScrollEnd) {
                            navigatorFragment
                                ?.evaluateJavascript(EpubScrolledToResourceEndScript)
                                ?.trim() == "true"
                        } else {
                            null
                        }
                        val isSecondColumnBlank = checksBlankColumn && navigatorFragment
                            ?.evaluateJavascript(EpubSecondColumnBlankScript)
                            ?.trim() == "true"
                        val current = publication.readingOrderIndexOf(locator)
                        val fragment = navigatorFragment
                        val paired = isSecondColumnBlank && totalPages == 1 && current != null &&
                            fragment != null && facing?.show(fragment, current) == true
                        val endsBook = paired && current == publication.readingOrder.lastIndex - 1
                        reportLocation(
                            locator = locator,
                            page = EpubResourcePage(
                                pageIndex = logicalPage,
                                totalPages = totalPages,
                                isSecondColumnBlank = isSecondColumnBlank && !paired,
                                nextResource = if (paired) current?.plus(1) else null,
                            ),
                            atBookEnd = endsBook || isEpubBookEnd(isLastResource, isScrollMode, logicalPage, totalPages, scrolledToEnd),
                        )
                    }
                }

                override fun onPageLoaded() {
                    installSameFileLinks()
                    activity.lifecycleScope.launch {
                        navigatorFragment?.let { fragment ->
                            if (continuous != null) {
                                continuous.refresh(latestTextScale.value)
                            } else applyEpubViewportPadding(
                                navigator = fragment,
                                publication = publication,
                                paddingPx = viewportSpacing.contentPaddingPx,
                                textScale = latestTextScale.value,
                                singlePage = preferences.layoutMode == EpubReaderLayoutMode.SinglePage,
                            )
                            curlHost.refreshColumns()
                        }
                    }
                }
            },
            configuration = epubNavigatorFragmentConfiguration(
                pageGutterPx = EpubSpreadPageGutterPx.takeIf { usesSpreadMargins },
                selectionActionModeCallback = EpubSelectionActionModeCallback(
                    delegate = curlHost.selectionActionModeCallback,
                    canTranslate = { latestTranslation.value?.openOnSelect == false },
                    onHighlight = highlightSelection?.let { selection ->
                        { withNote, finish ->
                            selectionFollower.highlightStarted()
                            selection.save(withNote, finish)
                        }
                    },
                    onTranslate = selectionFollower::translate,
                    onSelectionChanged = { active ->
                        highlightSelection?.changed(active)
                        if (active) selectionFollower.selectionChanged() else selectionFollower.selectionCleared()
                    },
                    onCopy = {
                        footnoteNavigationScope.withCurrentSelection(curlHost.navigator, null) { selection ->
                            activity.copyToClipboard(selection.text)
                        }
                    },
                ),
                onSameFileLink = { link ->
                    footnoteNavigationScope.launch { openAnchorLink(link, endnoteLink = null) }
                },
            ),
        )
        val fragment = fragmentFactory.instantiate(
            activity.classLoader,
            EpubNavigatorFragment::class.java.name,
        ) as EpubNavigatorFragment
        continuous?.onPosition = ::reportLocation
        continuous?.jump(resumePoint.startLocator(initialLocator))
        navigatorFragment = fragment
        curlHost.navigator = fragment
        fun turnByTap(target: PageCurlTarget, slide: (Boolean) -> Unit) {
            val animate = ValueAnimator.areAnimatorsEnabled()
            val slidePage = { if (facing?.turn(fragment, target, animate) != true) slide(animate) }
            if (!animate || !latestCurlEnabled.value) {
                slidePage()
                return
            }
            footnoteNavigationScope.launch {
                if (!curlTapTurner.turn(target)) slidePage()
            }
        }
        fun handlePageTap(side: ReaderTapSide): Boolean {
            if (continuous != null) {
                currentOverlay.value.toggle()
                return true
            }
            when (resolveEpubTapAction(side, fragment.settings.value.readingProgression)) {
                EpubTapAction.Previous -> turnByTap(PageCurlTarget.Previous) { fragment.goBackward(animated = it) }
                EpubTapAction.Next -> if (isAtBookEnd) {
                    latestOnEndNavigationRequested.value()
                } else {
                    turnByTap(PageCurlTarget.Next) { fragment.goForward(animated = it) }
                }
                EpubTapAction.ToggleOverlay -> currentOverlay.value.toggle()
            }
            return true
        }
        pageTaps.handler = ::handlePageTap
        val tapZoneListener = object : InputListener {
            override fun onTap(event: TapEvent): Boolean {
                val viewWidth = fragment.publicationView.width.toFloat()
                if (viewWidth <= 0f) return false
                // Readium's point is in its own view; the zones span the strips beside it too.
                val strip = latestSideStripPx.value
                val maxZoneWidth = ReaderTapZoneMaxWidth.value * fragment.resources.displayMetrics.density
                // A facing WebView has its own origin. Use the touch in the frame owning both pages.
                val x = pageTaps.touchX ?: (event.point.x + strip)
                return handlePageTap(readerTapSide(x, viewWidth + 2 * strip, maxZoneWidth))
            }
        }
        fragment.addInputListener(tapZoneListener)
        fragmentManager.beginTransaction()
            .replace(containerId, fragment, fragmentTag)
            .commitNowAllowingStateLoss()
        continuous?.bind(fragment.publicationView)
        attachedNavigator.value = fragment

        onDispose {
            highlightSelection?.dispose()
            attachedNavigator.value = null
            pageTaps.handler = null
            facing?.clear()
            curlHost.facingPages = null
            curlHost.navigator = null
            bookEndCheckJob?.cancel()
            footnoteNavigationJobs.toList().forEach { job -> job.cancel() }
            footnoteNavigationJobs.clear()
            val navigator = fragmentManager.findFragmentByTag(fragmentTag) as? EpubNavigatorFragment
            navigator?.let {
                it.removeInputListener(tapZoneListener)
                val lastLocation = continuous?.locator() ?: it.currentLocator.value
                resumePoint.onNavigatorRemoved(reflow?.passage(lastLocation) ?: lastLocation)
                latestOnLocationChanged.value(
                    lastLocation,
                    EpubResourcePage(pageIndex = 0, totalPages = null),
                    isAtBookEnd,
                )
            }
            continuous?.unbind()
            fragmentManager.findFragmentByTag(fragmentTag)?.let { existing ->
                fragmentManager.beginTransaction()
                    .remove(existing)
                    .commitNowAllowingStateLoss()
            }
        }
    }

    if (highlights != null) EpubHighlightsDecorations(attachedNavigator.value, highlights, preferences.theme)

    // When the card or sheet closes, the words stop being selected too.
    val translationOpen = translation?.isOpen == true
    LaunchedEffect(translationOpen) { selectionFollower.translationShown(translationOpen) }

    val previewPaged = preferences.layoutMode != EpubReaderLayoutMode.Scroll &&
        publication.metadata.presentation.layout != EpubLayout.FIXED
    LaunchedEffect(navigatorFactory, previewOpen) {
        if (!previewPaged) return@LaunchedEffect
        val navigator = fragmentManager.findFragmentByTag(fragmentTag) as? EpubNavigatorFragment
        navigator?.evaluateJavascript(if (previewOpen) EpubCapturePreviewLine else EpubReleasePreviewLine)
    }
    LaunchedEffect(fragmentTag, preferences, viewportSpacing.contentPaddingPx) {
        val navigator = fragmentManager.findFragmentByTag(fragmentTag) as? EpubNavigatorFragment
        curlHost.facingPages?.reset()
        navigator?.submitPreferences(preferences.toNavigatorPreferences())
        if (continuous != null) {
            continuous.refresh(textScale)
        } else navigator?.let {
            applyEpubViewportPadding(
                navigator = it,
                publication = publication,
                paddingPx = viewportSpacing.contentPaddingPx,
                textScale = textScale,
                singlePage = preferences.layoutMode == EpubReaderLayoutMode.SinglePage,
            )
            if (previewOpen && previewPaged) it.evaluateJavascript(EpubRestorePreviewLine)
        }
    }

    LaunchedEffect(navigationRequest, fragmentTag, publication) {
        val request = navigationRequest ?: return@LaunchedEffect
        val navigator = fragmentManager.findFragmentByTag(fragmentTag) as? EpubNavigatorFragment
        if (navigator == null) {
            (request as? EpubNoteNavigationRequest)?.onRefused?.invoke()
            onNavigationRequestConsumed()
            return@LaunchedEffect
        }
        when (request) {
            is EpubProgressSeekRequest -> {
                val target = continuous?.let { bookProgress.continuousSeek(request.progress) }
                val locator = if (target != null) {
                    publication.locatorFromLink(publication.readingOrder[target.resource])?.withContinuousProgression(
                        target.local, target.resource, bookProgress, publication.readingOrder.size,
                    )
                } else {
                    withContext(Dispatchers.IO) { publication.locateProgression(request.progress.toDouble()) }
                }
                locator?.let { navigator.go(it, animated = false) }
            }

            is EpubTocNavigationRequest -> {
                navigator.go(request.link, animated = false)
            }

            is EpubLocatorNavigationRequest -> {
                navigator.go(request.locator, animated = false)
            }

            is EpubNoteNavigationRequest -> {
                val tint = preferences.theme.colors.number.toArgb()
                if (!navigator.go(request.link, animated = false)) request.onRefused()
                footnoteNavigationScope.launch { navigator.markEpubNote(request.link, tint) }
            }
        }
        onNavigationRequestConsumed()
    }
}

/** The tap handling of the current navigator, for taps on the strips around it, which Readium never sees. */
private class EpubPageTaps {
    var touchX: Float? = null
    var handler: ((ReaderTapSide) -> Boolean)? = null

    fun onTap(side: ReaderTapSide) {
        handler?.invoke(side)
    }
}
