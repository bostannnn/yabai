package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.feature.updates.AppRelease
import com.example.unifiedreader.feature.updates.AppReleaseApk
import com.example.unifiedreader.feature.updates.AppUpdateActions
import com.example.unifiedreader.feature.updates.AppUpdateAutoCheckRow
import com.example.unifiedreader.feature.updates.AppUpdateDialog
import com.example.unifiedreader.feature.updates.AppUpdateDialogs
import com.example.unifiedreader.feature.updates.AppUpdateFailure
import com.example.unifiedreader.feature.updates.AppUpdateState
import com.example.unifiedreader.feature.updates.AppUpdateStatus
import com.example.unifiedreader.feature.updates.AppUpdateVersionRow
import com.example.unifiedreader.feature.updates.AppVersion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

/** Only drives presentation callbacks. No APK, permissions, network or installer. */
class LoopUpdateTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun updateStatesKeepDownloadCancellationSeparateFromDismissal() {
        val release = AppRelease(
            AppVersion(listOf(1, 2)), "1.2", listOf("Sharper covers", "Improved page turns"), "",
            AppReleaseApk("preview.apk", "", 24_000_000, null),
        )
        val state = mutableStateOf(AppUpdateState("1.1", currentRelease = release))
        val events = mutableListOf<String>()
        val actions = AppUpdateActions(
            onInstall = { error("Unexpected install") }, onOpenInstallSettings = { error("Unexpected permission") },
            onCancelDownload = { events += "stop" }, onCloseDialog = { events += "hide" },
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Column(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    AppUpdateVersionRow("1.1", state.value, actions)
                    AppUpdateAutoCheckRow(state.value, {})
                }
                AppUpdateDialogs(state.value, actions)
            }
        }
        fun show(name: String, status: AppUpdateStatus, dialog: AppUpdateDialog = AppUpdateDialog.Update) {
            rule.runOnIdle { state.value = state.value.copy(status = status, dialog = dialog) }
            rule.waitForIdle()
            if (dialog == AppUpdateDialog.None) rule.onRoot().captureLoop(name)
            else rule.onNode(isDialog()).captureLoop(name)
        }
        show("version", AppUpdateStatus.Idle, AppUpdateDialog.None)
        show("latest", AppUpdateStatus.UpToDate, AppUpdateDialog.None)
        rule.onNodeWithText("1.1 is the latest version").assertIsDisplayed()
        show("update", AppUpdateStatus.Available(release))
        show("install", AppUpdateStatus.Downloading(release, 12_000_000, 24_000_000))
        rule.onNodeWithText("50%").assertIsDisplayed()
        rule.onNodeWithText("Hide").performClick()
        rule.onNode(hasText("Cancel") and hasAnyAncestor(isDialog())).performClick()
        rule.runOnIdle { assertEquals(listOf("hide", "stop"), events) }
        show("ready", AppUpdateStatus.Downloaded(release))
        show("permission", AppUpdateStatus.Downloaded(release), AppUpdateDialog.InstallPermission)
        show("installing", AppUpdateStatus.Installing(release))
        show("updated", AppUpdateStatus.Idle, AppUpdateDialog.WhatsNew)
        listOf(
            "checksum" to AppUpdateFailure.Damaged,
            "space" to AppUpdateFailure.NotEnoughSpace(24_000_000, 8_000_000),
            "interrupted" to AppUpdateFailure.InstallCancelled,
            "wrongkey" to AppUpdateFailure.DifferentKey,
            "notapp" to AppUpdateFailure.NotThisApp,
            "older" to AppUpdateFailure.NotNewer,
            "checkfailed" to AppUpdateFailure.CheckFailed,
            "downloadfailed" to AppUpdateFailure.DownloadFailed(1_000_000, 24_000_000),
            "installfailed" to AppUpdateFailure.InstallFailed(null),
        ).forEach { (name, failure) ->
            show(name, AppUpdateStatus.Failed(failure, release))
            rule.onNodeWithText("App update").assertIsDisplayed()
        }
    }
}
