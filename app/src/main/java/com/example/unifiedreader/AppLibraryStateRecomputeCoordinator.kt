package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryDerivedState
import com.example.unifiedreader.feature.library.LibraryDerivedStateComputer
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesStateComputer
import dagger.hilt.android.scopes.ViewModelScoped
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

@ViewModelScoped
class AppLibraryStateRecomputeCoordinator @Inject constructor(
    private val libraryDerivedStateComputer: LibraryDerivedStateComputer,
    private val libraryShelvesStateComputer: LibraryShelvesStateComputer,
    // Hilt injects the real (DB-sourced) resolver; the no-op default keeps the ~dozen manual test
    // constructions on the in-memory shelves path unchanged.
    private val shelvesInputResolver: LibraryShelvesInputResolver = LibraryShelvesInputResolver { null },
    private val appDispatchers: AppDispatchers,
) {
    private var latestState: AppUiState? = null
    private var appliedDerivedSignature: AppLibraryDerivedStateSignature? = null
    private var appliedDerivedState: LibraryDerivedState? = null
    private var appliedShelvesSignature: AppLibraryShelvesStateSignature? = null
    private var appliedShelvesState: LibraryShelvesState? = null
    private var deferredSeed: LibraryShelvesState? = null
    private val pendingRecompute = AppLibraryPendingRecompute(
        appDispatchers = appDispatchers,
        computeDerivedState = { state ->
            libraryDerivedStateComputer.compute(state.toLibraryDerivedStateInput())
        },
        computeShelvesState = libraryShelvesStateComputer::compute,
        shelvesInputResolver = shelvesInputResolver,
    )
    private val retainedPresentations = AppLibraryRetainedPresentations()
    internal val warmup = AppLibraryPresentationWarmup(pendingRecompute, retainedPresentations) { latestState }

    fun initialize(
        baseState: AppUiState,
    ): AppUiState {
        val derivedState = libraryDerivedStateComputer.computeQuick(baseState.toLibraryDerivedStateInput())
        val projectedState = baseState.withLibraryDerivedState(derivedState)
        val shelvesSignature = projectedState.libraryShelvesStateSignature()
        val computedShelvesState = if (projectedState.shouldReserveLibraryShelvesSlot) {
            libraryShelvesStateComputer.compute(projectedState.toLibraryShelvesInput())
        } else {
            LibraryShelvesState()
        }
        val stateWithShelves = projectedState.withLibraryShelvesState(computedShelvesState)
        val initializedState = presentShelvesState(
            state = stateWithShelves,
            isLoading = stateWithShelves.shouldShowLibraryShelvesLoading,
        )
        appliedDerivedSignature = baseState.libraryDerivedStateSignature()
        appliedDerivedState = derivedState
        appliedShelvesSignature = shelvesSignature.takeIf { projectedState.shouldReserveLibraryShelvesSlot }
        appliedShelvesState = computedShelvesState.takeIf { projectedState.shouldReserveLibraryShelvesSlot }
        return initializedState.also { state ->
            retainedPresentations.retain(state)
            latestState = state
        }
    }

    /**
     * Computes the shelves from the DB-sourced input (Kavita) at cold start and publishes them, so the
     * shelves don't sit in the loading state for the ~seconds it takes the full catalog to hydrate into
     * memory. No-op when there is no DB-sourced input, when shelves aren't shown, when the DB has no
     * shelf content, or once the catalog has already hydrated (the signature-driven recompute owns
     * shelves from then on).
     */
    fun seedColdStartShelves(
        scope: CoroutineScope,
        publishState: (AppUiState) -> Unit,
    ) {
        val state = latestState ?: return
        if (!state.shouldReserveLibraryShelvesSlot || state.isSelectedSourceHydrated) return
        scope.launch {
            val input = shelvesInputResolver.resolve(state) ?: return@launch
            val shelvesState = pendingRecompute.shelves(input)
            if (!shelvesState.hasContent) return@launch
            val latest = latestState ?: return@launch
            // A pending switch can still carry the previous server's grid until its recompute lands.
            if (latest.isSelectedSourceHydrated ||
                !latest.shouldReserveLibraryShelvesSlot ||
                latest.selectedSource != state.selectedSource
            ) {
                return@launch
            }
            if (latest.libraryDerivedStateSignature() != appliedDerivedSignature) {
                // A grid-only recompute won't supply shelves. Keep its seed until the grid matches.
                if (latest.libraryShelvesStateSignature() == appliedShelvesSignature) deferredSeed = shelvesState
                return@launch
            }
            // Key to the current state's signature so the merge below applies the seeded shelves, and
            // pre-hydration updates (same signature) keep showing them instead of the empty placeholder.
            appliedShelvesSignature = latest.libraryShelvesStateSignature()
            appliedShelvesState = shelvesState
            val mergedState = mergeAppliedLibraryState(latest)
            val nextState = presentShelvesState(
                state = mergedState,
                isLoading = mergedState.shouldShowLibraryShelvesLoading,
            )
            latestState = nextState
            retainedPresentations.retain(nextState)
            publishState(nextState)
        }
    }

    fun updateState(
        currentState: AppUiState,
        transform: (AppUiState) -> AppUiState,
        scope: CoroutineScope,
        publishState: (AppUiState) -> Unit,
    ) {
        val previousState = latestState ?: currentState
        val nextBaseState = transform(previousState)
        latestState = nextBaseState
        // A reader leaves topLevel == Library. Keep both recomputes and warmup idle behind it,
        // preserve the presentation and catch up once when the reader closes.
        val opening = nextBaseState.opensLibraryViewFrom(previousState)
        val opened = if (opening) openingPresentation(nextBaseState) else null
        val isLibraryPresentationActive = nextBaseState.isLibraryPresentationActive
        val derivedSignature = nextBaseState.libraryDerivedStateSignature()
        val shelvesSignature = nextBaseState.libraryShelvesStateSignature()
        if (shelvesSignature != appliedShelvesSignature || nextBaseState.isSelectedSourceHydrated) deferredSeed = null
        val shouldComputeDerived = isLibraryPresentationActive &&
            derivedSignature != appliedDerivedSignature
        val shouldComputeShelves = isLibraryPresentationActive &&
            nextBaseState.shouldReserveLibraryShelvesSlot &&
            shelvesSignature != appliedShelvesSignature
        if (!shouldComputeDerived && !shouldComputeShelves) {
            pendingRecompute.cancel()
            // Back can beat the pending recompute. The applied signatures match the destination,
            // but the screen may still show another server or a quick projection of another view.
            val stablePresentationState = if (isLibraryPresentationActive) {
                mergeAppliedLibraryState(nextBaseState)
            } else {
                nextBaseState.withLibraryPresentation(currentState.libraryPresentation())
            }
            val stableState = presentShelvesState(
                state = stablePresentationState,
                isLoading = stablePresentationState.shouldShowLibraryShelvesLoading,
            )
            latestState = stableState
            if (isLibraryPresentationActive) retainedPresentations.retain(stableState)
            warmup.update(stableState)
            publishState(stableState)
            return
        }
        warmup.pause()
        val derivedKey = derivedSignature.takeIf { shouldComputeDerived }
        val shelvesKey = shelvesSignature.takeIf { shouldComputeShelves }
        // A cold open follows Kavita's coherent wait, including on updates that beat its first commit.
        val immediate = when {
            opening -> opened
            nextBaseState.opensLibraryViewFrom(currentState) -> null
            else -> pendingRecompute.inView(nextBaseState, previousState, derivedKey, shelvesKey) {
                quickProjection(nextBaseState, previousState, shouldComputeDerived, shouldComputeShelves, shelvesSignature)
            }
        }
        if (immediate != null) {
            latestState = immediate
            publishState(immediate)
        }
        val pendingShelves = shelvesKey?.takeUnless { it == appliedShelvesSignature }
        scheduleLibraryRecompute(nextBaseState, derivedKey, pendingShelves, scope, publishState)
    }

    private fun openingPresentation(state: AppUiState): AppUiState? {
        // A hidden startup projection may have exactly the prepared view's signatures. Keep it
        // only as a seed on a miss, never merge it over a full presentation or skip enrichment.
        val prepared = retainedPresentations.hasPreparation(state)
        val matchesGrid = state.libraryDerivedStateSignature() == appliedDerivedSignature
        val matchesShelves = state.libraryShelvesStateSignature() == appliedShelvesSignature
        val saved = retainedPresentations.presentationFor(state)
        val seed = if (saved == null && matchesGrid && matchesShelves) mergeAppliedLibraryState(state) else null
        if (matchesGrid && (prepared || seed?.libraryHasAllBadges == false)) appliedDerivedSignature = null
        if (matchesShelves && prepared) appliedShelvesSignature = null
        val restored = saved?.let { mergeAppliedLibraryState(state.withLibraryPresentation(it)) } ?: seed ?: return null
        return presentShelvesState(restored, restored.shouldShowLibraryShelvesLoading)
    }

    private fun quickProjection(
        nextBaseState: AppUiState,
        previousState: AppUiState,
        shouldComputeDerived: Boolean,
        shouldComputeShelves: Boolean,
        shelvesSignature: AppLibraryShelvesStateSignature,
    ): AppUiState {
        if (shouldComputeShelves) {
            appliedShelvesSignature = shelvesSignature
            appliedShelvesState = libraryShelvesStateComputer.compute(nextBaseState.toLibraryShelvesInput())
        }
        val projectedState = if (shouldComputeDerived) {
            nextBaseState.withQuickLibraryDerivedState(
                derivedState = libraryDerivedStateComputer.computeQuick(nextBaseState.toLibraryDerivedStateInput()),
                previousState = previousState,
            )
        } else {
            nextBaseState
        }
        val mergedProjectedState = mergeAppliedLibraryState(projectedState)
        val retainedShelvesState = retainedShelvesStateFor(mergedProjectedState, shelvesSignature)
        val nextState = presentShelvesState(
            state = mergedProjectedState,
            isLoading = mergedProjectedState.shouldShowLibraryShelvesLoading,
            retainedShelvesState = retainedShelvesState,
        )
        retainedPresentations.retain(nextState)
        return nextState
    }

    private fun scheduleLibraryRecompute(
        baseState: AppUiState,
        derivedSignature: AppLibraryDerivedStateSignature?,
        shelvesSignature: AppLibraryShelvesStateSignature?,
        scope: CoroutineScope,
        publishState: (AppUiState) -> Unit,
    ) {
        if (derivedSignature == null && shelvesSignature == null) {
            pendingRecompute.cancel()
            warmup.update(baseState)
            return
        }
        pendingRecompute.schedule(
            baseState = baseState,
            derivedKey = derivedSignature,
            shelvesKey = shelvesSignature,
            scope = scope,
            onComputed = onComputed@{ computedState ->
                val latest = latestState ?: return@onComputed
                if (derivedSignature != null && latest.libraryDerivedStateSignature() == derivedSignature) {
                    appliedDerivedSignature = derivedSignature
                    appliedDerivedState = computedState.derivedState
                }
                if (shelvesSignature != null && latest.libraryShelvesStateSignature() == shelvesSignature) {
                    appliedShelvesSignature = shelvesSignature
                    appliedShelvesState = computedState.shelvesState
                }
                val start = LibraryPerfLog.startNanos()
                val applied = mergeAppliedLibraryState(latest)
                val mergedState = presentShelvesState(
                    state = applied,
                    isLoading = applied.shouldShowLibraryShelvesLoading,
                    retainedShelvesState = retainedShelvesStateFor(applied, applied.libraryShelvesStateSignature()),
                )
                latestState = mergedState
                retainedPresentations.retain(mergedState)
                warmup.update(mergedState)
                publishState(mergedState)
                AppCatalogPerf.of(mergedState.items)?.publish(start, mergedState)
            },
        )
    }

    private fun mergeAppliedLibraryState(
        state: AppUiState,
    ): AppUiState {
        var mergedState = state
        if (state.libraryDerivedStateSignature() == appliedDerivedSignature) {
            deferredSeed?.let {
                appliedShelvesState = it
                deferredSeed = null
            }
            appliedDerivedState?.let { derivedState ->
                mergedState = mergedState.withLibraryDerivedState(derivedState)
            }
        }
        if (state.libraryShelvesStateSignature() == appliedShelvesSignature) {
            appliedShelvesState?.let { shelvesState ->
                mergedState = mergedState.withLibraryShelvesState(shelvesState)
            }
        }
        return mergedState
    }

    private fun presentShelvesState(
        state: AppUiState,
        isLoading: Boolean,
        retainedShelvesState: LibraryShelvesState? = null,
    ): AppUiState {
        val shelvesState = when {
            !state.shouldReserveLibraryShelvesSlot -> LibraryShelvesState()
            isLoading -> state.libraryShelvesState
                .takeIf(LibraryShelvesState::hasContent)
                ?.asLoading()
                ?: retainedShelvesState
                ?: state.libraryShelvesState
                .asLoading()
            else -> state.libraryShelvesState.ready()
        }
        return state.withLibraryShelvesState(shelvesState)
    }

    private fun retainedShelvesStateFor(
        state: AppUiState,
        shelvesSignature: AppLibraryShelvesStateSignature,
    ): LibraryShelvesState? {
        retainedAppliedShelvesStateFor(shelvesSignature)?.let { shelvesState ->
            return shelvesState
        }
        return retainedPresentations.loadingRootShelvesFor(state)
    }

    private fun retainedAppliedShelvesStateFor(
        shelvesSignature: AppLibraryShelvesStateSignature,
    ): LibraryShelvesState? {
        val appliedSignature = appliedShelvesSignature ?: return null
        if (appliedSignature.selectedSource != shelvesSignature.selectedSource) return null
        if (appliedSignature.items != shelvesSignature.items) return null
        return appliedShelvesState
            ?.takeIf(LibraryShelvesState::hasContent)
            ?.asLoading()
    }
}

internal data class AppLibraryDerivedStateSignature(
    val selectedSource: com.example.unifiedreader.core.model.SourceType,
    val libraries: IdentityBox<List<*>>,
    val items: IdentityBox<List<*>>,
    val selectedLibraryFilters: com.example.unifiedreader.core.model.LibraryFilterState,
    val selectedLibrarySearchQuery: String,
    val selectedLibrarySortMode: com.example.unifiedreader.core.model.LibrarySortMode,
    val selectedLibrarySortReversed: Boolean,
    // Compared by content (not instance identity): these small maps/sets are frequently rebuilt with
    // identical content (e.g. a new JournalSnapshot on every reading event rebuilds entryByItemId),
    // and identity comparison would force a full catalog recompute for a change that isn't there.
    val progressByItemId: Map<*, *>,
    val journalEntryByItemId: Map<*, *>,
    val downloadedRemoteItemIds: Set<*>,
    val locallyAvailableRemoteItemIds: Set<*>,
    val downloadingRemoteItemIds: Set<*>,
    val selectedSeriesKeys: Map<SourceType, String>,
)

internal data class AppLibraryShelvesStateSignature(
    val selectedSource: com.example.unifiedreader.core.model.SourceType,
    val items: IdentityBox<List<*>>,
    val progressByItemId: Map<*, *>,
)

internal fun AppUiState.libraryDerivedStateSignature(): AppLibraryDerivedStateSignature = AppLibraryDerivedStateSignature(
    selectedSource = selectedSource,
    libraries = IdentityBox(libraries),
    items = IdentityBox(items),
    selectedLibraryFilters = selectedLibraryFilters,
    selectedLibrarySearchQuery = selectedLibrarySearchQuery,
    selectedLibrarySortMode = selectedLibrarySortMode,
    selectedLibrarySortReversed = selectedLibrarySortReversed,
    progressByItemId = progressByItemId,
    journalEntryByItemId = journalSnapshot.entryByItemId,
    downloadedRemoteItemIds = downloadedRemoteItemIds,
    locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds,
    downloadingRemoteItemIds = downloadingRemoteItemIds,
    selectedSeriesKeys = selectedSeriesKeys,
)

internal fun AppUiState.libraryShelvesStateSignature(): AppLibraryShelvesStateSignature = AppLibraryShelvesStateSignature(
    selectedSource = selectedSource,
    items = IdentityBox(items),
    progressByItemId = progressByItemId,
)

private val AppUiState.shouldShowLibraryShelvesLoading: Boolean
    get() = shouldReserveLibraryShelvesSlot &&
        !isSelectedSourceHydrated &&
        !libraryShelvesState.hasContent

internal class IdentityBox<T : Any?>(
    private val value: T,
) {
    override fun equals(
        other: Any?,
    ): Boolean = other is IdentityBox<*> && value === other.value

    override fun hashCode(): Int = System.identityHashCode(value)
}

