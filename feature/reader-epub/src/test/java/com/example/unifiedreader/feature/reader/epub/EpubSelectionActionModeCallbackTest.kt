package com.example.unifiedreader.feature.reader.epub

import android.app.Activity
import android.view.ActionMode
import android.view.Menu
import android.view.MenuItem
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class EpubSelectionActionModeCallbackTest {
    private var finished = false
    private var saves = 0
    private var copies = 0
    private var translations = 0
    private var note: Boolean? = null
    private var finishAfterRead: (() -> Unit)? = null

    @Test
    fun highlightAndNotePrecedeTranslateAndCopy() {
        val (callback, mode) = toolbar(translate = true)
        assertEquals(listOf("Highlight", "Note", "Translate", "Copy"), mode.labels())
        callback.onActionItemClicked(mode, mode.menu.getItem(0))
        assertEquals(false, note)
        assertFalse(finished)
        checkNotNull(finishAfterRead).invoke()
        assertTrue(finished)
    }

    @Test
    fun automaticTranslationKeepsBothHighlightActions() {
        val (callback, mode) = toolbar(translate = false)
        assertEquals(listOf("Highlight", "Note", "Copy"), mode.labels())
        callback.onActionItemClicked(mode, mode.menu.getItem(1))
        assertEquals(true, note)
        checkNotNull(finishAfterRead).invoke()
        assertTrue(finished)
    }

    @Test
    fun highlightAndNoteShareOneSaveUntilTheModeFinishes() {
        val (callback, mode) = toolbar(translate = true)
        repeat(2) { callback.onActionItemClicked(mode, mode.menu.getItem(0)) }
        callback.onActionItemClicked(mode, mode.menu.getItem(1))
        assertEquals(1, saves)
        assertEquals(false, note)
        assertFalse(finished)
        checkNotNull(finishAfterRead).invoke()
        assertTrue(finished)
    }

    @Test
    fun copyFinishesWithOrWithoutTranslate() {
        listOf(true, false).forEach { available ->
            finished = false
            val (callback, mode) = toolbar(translate = available)
            callback.onActionItemClicked(mode, mode.menu.getItem(mode.labels().indexOf("Copy")))
            assertTrue(finished)
        }
        assertEquals(2, copies)
        assertEquals(0, translations)
        assertEquals(0, saves)
    }

    @Test
    fun translateDispatchesAndFinishesWhenOffered() {
        val (callback, mode) = toolbar(translate = true)
        callback.onActionItemClicked(mode, mode.menu.getItem(mode.labels().indexOf("Translate")))
        assertTrue(finished)
        assertEquals(1, translations)
        assertEquals(0, copies)
        assertEquals(0, saves)
    }

    private fun ActionMode.labels() = (0 until menu.size()).map { menu.getItem(it).title.toString() }

    private fun toolbar(translate: Boolean): Pair<EpubSelectionActionModeCallback, ActionMode> {
        val delegate = object : ActionMode.Callback {
            override fun onCreateActionMode(mode: ActionMode, menu: Menu) = true
            override fun onPrepareActionMode(mode: ActionMode, menu: Menu) = false
            override fun onActionItemClicked(mode: ActionMode, item: MenuItem) = false
            override fun onDestroyActionMode(mode: ActionMode) {
                finished = true
            }
        }
        val callback = EpubSelectionActionModeCallback(
            delegate = delegate,
            canTranslate = { translate },
            onHighlight = { withNote, done ->
                saves++
                note = withNote
                finishAfterRead = done
            },
            onTranslate = { translations++ },
            onCopy = { copies++ },
            onSelectionChanged = {},
        )
        val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
        return callback to checkNotNull(activity.startActionMode(callback))
    }
}
