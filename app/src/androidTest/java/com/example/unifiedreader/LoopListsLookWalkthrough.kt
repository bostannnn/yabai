package com.example.unifiedreader

import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SourceType.BOOKORBIT
import com.example.unifiedreader.core.model.SourceType.GRIMMORY
import com.example.unifiedreader.core.model.SourceType.KAVITA
import com.example.unifiedreader.feature.lists.ListPreference
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.settings.ThemeMode
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/** Manual drawer walk on an empty emulator. Try -e listsLook true -e theme Paper -e place KAVITA. */
class LoopListsLookWalkthrough {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    @Test
    fun hold() {
        val args = InstrumentationRegistry.getArguments()
        assumeTrue(args.getString("listsLook") == "true")
        val count = args.getString("places")?.toIntOrNull() ?: DefaultPlaces
        val fixture = LoopListsFixture().apply {
            theme = if (args.getString("theme") == "Paper") ThemeMode.Paper else ThemeMode.Graphite
            populate(count.coerceIn(1, DefaultPlaces), args.getString("place"))
        }
        rule.runOnUiThread { rule.activity.enableEdgeToEdge() }
        rule.setContent { fixture.Content() }
        val seconds = args.getString("holdSeconds")?.toLongOrNull() ?: DefaultHoldSeconds
        val until = System.currentTimeMillis() + seconds * 1_000L
        rule.mainClock.autoAdvance = false
        while (System.currentTimeMillis() < until) {
            rule.mainClock.advanceTimeBy(FrameMillis)
            Thread.sleep(FrameMillis)
        }
    }
}

private fun LoopListsFixture.populate(count: Int, place: String?) {
    sourceOrder = listOf(GRIMMORY, KAVITA, BOOKORBIT, SourceType.LOCAL)
    val selected = sourceOrder.take(DefaultPlaces - 1).firstOrNull { it.name == place }
    val included = (listOfNotNull(selected) + sourceOrder).distinct().take(count - 1)
    own = own.dropLast(1) + listOf(
        list("maps", "Lost maps", 18..24),
        list("quiet", "Quiet afternoons", 31..40),
        list("train", "For the night train", 22..27),
    ) + own.last()
    servers = buildList {
        if (GRIMMORY in included) {
            addAll(shelves(GRIMMORY, listOf("Book club", "Classics", "Essays", "New voices", "Poetry", "Travel")))
        }
        if (KAVITA in included) addAll(kavitaLists())
        if (BOOKORBIT in included) {
            addAll(shelves(BOOKORBIT, listOf("A distant sun", "Beyond Earth", "City lights", "First contact", "Moons")))
        }
    }
    preferences = mapOf(
        "winter" to ListPreference(pinnedAtEpochMillis = 1L),
        "k-12" to ListPreference(pinnedAtEpochMillis = 2L),
        "k-16" to ListPreference(hidden = true),
        "k-55" to ListPreference(hidden = true),
    )
    state.filter = when {
        selected != null && selected in included -> ListsFilter.Server(selected)
        place == "YOURS" || place == "yours" -> ListsFilter.Yours
        else -> ListsFilter.All
    }
}

private fun LoopListsFixture.shelves(source: SourceType, names: List<String>) = names.mapIndexed { index, name ->
    list("$source-$index", name, index * 6..index * 6 + 4 + index, UserListKind.ServerShelf, source)
        .copy(order = UserListOrder.DateAdded, lastOpenedAtEpochMillis = index.toLong())
}

private fun LoopListsFixture.kavitaLists() = List(KavitaCount) { index ->
    val cycle = index / Titles.size
    val name = "${Titles[index % Titles.size]} · Volume ${cycle + 1}"
    val kind = if (index % 2 == 0) UserListKind.ServerReadingList else UserListKind.ServerCollection
    val holds = if (index == 8) 3..3 else index..index + 3 + index % 14
    list("k-$index", name, holds, kind, KAVITA).copy(
        lastOpenedAtEpochMillis = if (index < 6) (6 - index).toLong() else 0L,
        order = if (kind == UserListKind.ServerCollection) UserListOrder.Title else UserListOrder.Custom,
    )
}

private val Titles = listOf(
    "After midnight", "Blue hour", "Copper forest", "Deep space", "Echoes", "Firefly", "Glass city", "Harbour",
    "Island of stars", "Juniper", "Kingdom of rain", "Lanterns", "Moonrise", "Night run", "Orchard", "Paper birds",
    "Quiet sea", "Red planet", "Silver river", "The long way home", "Undertow", "Violet sky", "Wild coast",
    "Xenon", "Yesterday", "Zero hour",
)
private const val DefaultPlaces = 4
private const val DefaultHoldSeconds = 300L
private const val FrameMillis = 32L
private const val KavitaCount = 120
