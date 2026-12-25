package com.example.unifiedreader.feature.settings

import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class RestoreAccountOnLeaveTest {
    private val source = SourceType.KAVITA
    private var restores = 0
    private var page by mutableStateOf<SettingsPage?>(SettingsPage.SourceDetail(source, SourceTopic.Account))
    private var inSettings by mutableStateOf(true)
    private var connecting by mutableStateOf(false)
    private val controller = Robolectric.buildActivity(ComponentActivity::class.java).setup()

    private fun show(activity: ComponentActivity) {
        activity.setContent { if (inSettings) RestoreAccountOnLeave(page, listOf(entry())) }
        settle()
    }

    private fun entry() = SourceSettingsEntry(
        source, RemoteSourceConnectionUiState(source, hasStoredSession = true, isConnecting = connecting),
        RemoteSourceSettingsActions({}, {}, {}, {}, {}, {}, {}, null, {}, {}, {}, {}, onCancelConnect = { restores++ }),
        SourceConnectivityState.Online,
    )

    private fun settle() = shadowOf(Looper.getMainLooper()).idle()

    @Test
    fun `back to the server and leaving Settings both restore it once`() {
        show(controller.get())
        page = SettingsPage.Source(source)
        settle()
        assertEquals(1, restores)
        inSettings = false
        settle()
        assertEquals("the form was already left", 1, restores)

        page = SettingsPage.SourceDetail(source, SourceTopic.Account)
        inSettings = true
        settle()
        inSettings = false
        settle()
        assertEquals(2, restores)
    }

    @Test
    fun `leaving Settings lets a sign-in finish`() {
        connecting = true
        show(controller.get())
        inSettings = false
        settle()
        assertEquals(0, restores)
    }

    @Test
    fun `turning the device keeps what was typed`() {
        show(controller.get())
        controller.recreate()
        settle()
        assertEquals(0, restores)
    }
}
