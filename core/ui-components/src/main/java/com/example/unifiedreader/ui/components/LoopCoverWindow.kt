package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.drawscope.DrawScope

/** [rememberLoopCoverGround] for a whole pile: only the cards around the front one are read. */
@Composable
fun rememberLoopCoverGround(state: AppCoverPileState, tones: List<LoopCoverTones>): DrawScope.() -> Unit =
    rememberLoopCoverGround(state, appCoverPileWindow(state.front, tones.size).associateWith { tones[it] })

/** The colours of [LoopCoverField] at this moment, for a place that draws them itself. Read them while drawing. */
@Composable
fun rememberLoopCoverTones(state: AppCoverPileState, tones: List<LoopCoverTones>): () -> LoopCoverTones =
    rememberLoopCoverTones(state, appCoverPileWindow(state.front, tones.size).associateWith { tones[it] })
