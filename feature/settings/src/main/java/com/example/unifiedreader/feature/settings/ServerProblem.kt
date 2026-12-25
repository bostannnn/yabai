package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.appTextButtonOnEdge
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** What went wrong with a server in the reader's words, and the server's or the network's own words behind Details. */
internal data class ServerProblem(val text: String, val details: String? = null)

/**
 * A server that doesn't answer is said plainly: what still works when [signedIn], what to check when not.
 * [next] says it another way where neither fits. A server that answers with a fault of its own (5xx: it is starting,
 * or stands behind a proxy that can't find it) is said the same way. Any other answer (a wrong password, say)
 * already names its cause and is shown as it is.
 */
internal fun serverProblem(
    source: SourceType,
    message: String,
    signedIn: Boolean,
    unreachable: Boolean = false,
    next: String = if (signedIn) "Showing what's on this device." else "Check the address, and that the server is on.",
): ServerProblem {
    val name = source.displayName()
    return when {
        unreachable || UnreachableSigns.any { it in message.lowercase() } ->
            ServerProblem(text = "Can't reach $name. $next", details = message)
        ServerFault.containsMatchIn(message) ->
            ServerProblem(text = "$name isn't working right now. $next", details = message)
        else -> ServerProblem(message)
    }
}

private val ServerFault = Regex("""\(5\d\d\b""")

private val UnreachableSigns = listOf(
    "failed to connect", "unable to resolve host", "connection refused", "timeout", "timed out", "unreachable",
    "unexpected end of stream", "connection reset", "connection was lost",
)

@Composable
internal fun ServerProblemText(problem: ServerProblem, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    var open by rememberSaveable(problem) { mutableStateOf(false) }
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(problem.text, style = MaterialTheme.typography.bodyMedium, color = colors.alert)
        if (problem.details == null) return@Column
        if (open) Text(problem.details, style = MaterialTheme.typography.bodySmall, color = colors.muted)
        AppTextButton(onClick = { open = !open }, modifier = Modifier.appTextButtonOnEdge()) {
            Text(if (open) "Hide details" else "Details")
        }
    }
}

/** The same on the first launch, where the problem is the page's own line under its headline. */
@Composable
internal fun ServerProblemLead(problem: ServerProblem) {
    var open by rememberSaveable(problem) { mutableStateOf(false) }
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        SourceStartLead(problem.text)
        if (problem.details == null) return@Column
        AppTextButton(onClick = { open = !open }, modifier = Modifier.appTextButtonOnEdge()) {
            Text(if (open) "Hide details" else "Details")
        }
        if (open) Text(problem.details, style = MaterialTheme.typography.bodySmall, color = LocalLoopColors.current.muted)
    }
}
