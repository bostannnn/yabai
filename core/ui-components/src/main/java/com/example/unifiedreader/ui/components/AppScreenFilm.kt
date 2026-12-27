package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.SeekableTransitionState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/** A change that an [AppScreenHost] leaves to somebody else. Both screens stay until it has played. */
interface AppScreenFilm<S> {
    fun plays(from: S, to: S): Boolean
    suspend fun play(to: S)
    fun pull(to: S, share: Float)
}

/** A reversal keeps the same pair on stage, including when the destination is still currentState. */
internal class ScreenFilmRun<S>(private val seek: SeekableTransitionState<S>) {
    var underneath: S? = null
    var playing by mutableStateOf(false)
        private set
    var zIndex = 0f
        private set
    private var pair: Pair<S, S>? = null

    suspend fun move(screen: S, back: AppScreenBack<S>?, gesture: AppScreenBackGesture, film: AppScreenFilm<S>?) {
        val pulling = gesture.active && back != null
        val target = if (pulling) back.target else screen
        val continuing = contains(target)
        val change = seek.currentState != target || seek.targetState != target
        val starts = !continuing && change && film?.plays(seek.currentState, target) == true
        if (film != null && (continuing || starts)) {
            prepare(target, starts)
            if (pulling) {
                film.pull(target, gesture.progress)
            } else {
                film.play(screen)
                seek.snapTo(screen)
                clear()
            }
        } else {
            clear()
            if (pulling) {
                seek.seekTo(gesture.progress * GestureShare, target)
            } else if (change) {
                seek.animateTo(screen)
            }
        }
        if (!pulling) gesture.follows = false
    }

    private fun contains(target: S): Boolean {
        val path = pair ?: return false
        return target == path.first || target == path.second
    }

    private suspend fun prepare(target: S, starts: Boolean) {
        if (starts) {
            pair = seek.currentState to target
            zIndex = if (target == underneath) -1f else 1f
            playing = true
        }
        val destination = checkNotNull(pair).second
        if (seek.targetState != destination) seek.seekTo(0f, destination)
    }

    private fun clear() {
        playing = false
        pair = null
    }
}
