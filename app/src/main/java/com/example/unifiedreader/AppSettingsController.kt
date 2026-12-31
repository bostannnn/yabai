package com.example.unifiedreader

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.SettingsStateCoordinator
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.AppToastState
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

class AppSettingsController @Inject constructor(
    private val settingsStateCoordinator: SettingsStateCoordinator,
    private val bookOrbitUploads: BookOrbitUploadStatus? = null,
    private val discard: DiscardUnsentReadingUseCase? = null,
) {
    fun uploads(scope: CoroutineScope, toasts: AppToastState) =
        bookOrbitUploads?.observe(scope) { toasts.show(AppToastMessage(it, icon = AppToastIcon.Error)) }

    fun discardReading(scope: CoroutineScope, toasts: AppToastState): ((String, List<Any>) -> Unit)? {
        val action = discard ?: return null
        return { id, shown ->
            scope.launch {
                runSuspendCatching { action(id, shown) }.onFailure {
                    toasts.show(AppToastMessage("Couldn’t discard reading. Try again.", AppToastIcon.Error))
                }
            }
        }
    }

    fun restoreState(
        updateState: AppUiStateUpdater,
    ) {
        val initialState = settingsStateCoordinator.restoreState()
        updateState { state -> state.withSettingsState(initialState) }
    }

    fun onThemeModeSelected(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        themeMode: ThemeMode,
    ) {
        val selection = settingsStateCoordinator.selectThemeMode(
            currentState = currentState.toSettingsState(),
            themeMode = themeMode,
        ) ?: return
        updateState { state -> state.withSettingsState(selection.state) }
        scope.launch {
            settingsStateCoordinator.persistThemeMode(selection.themeMode)
        }
    }
}
