package com.example.unifiedreader.data.kavita

import com.example.unifiedreader.core.network.buildHttpClient
import java.io.File
import java.io.IOException
import java.nio.file.Files
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Only the disposable loopback account supplied by the acceptance runner. */
class LoopKavitaInterruptionTest {
    @Test
    fun retryInterruptedChapter() {
        val port = System.getenv("YABAI_KAVITA_QA_PORT")?.toUShortOrNull()
        assumeTrue("Requires the local Kavita acceptance runner", port != null)
        val credentials = Json.parseToJsonElement(File(System.getenv("YABAI_KAVITA_QA_AUTH")).readText()).jsonObject
        val chapter = requireNotNull(System.getenv("YABAI_KAVITA_QA_CHAPTER")).toInt().toString()
        val expected = File(System.getenv("YABAI_KAVITA_QA_BOOK")).readBytes()
        val client = buildHttpClient()
        val file = Files.createTempFile("yabai-kavita", ".part").toFile()
        try {
            runBlocking {
                val api = KtorKavitaApi(client, "http://127.0.0.1:$port")
                val session = api.login(
                    credentials.getValue("username").jsonPrimitive.content,
                    credentials.getValue("password").jsonPrimitive.content,
                )
                suspend fun fetch() = api.downloadChapter(session.accessToken, chapter, session.apiKey, file)
                val failure = runCatching { fetch() }.exceptionOrNull()
                assertTrue("Expected a transport failure", failure is IOException)
                val partial = file.readBytes()
                assertTrue(partial.size in 1 until expected.size)
                assertTrue(partial.contentEquals(expected.copyOf(partial.size)))
                fetch()
                assertTrue("Recovered bytes differ from the original chapter", file.readBytes().contentEquals(expected))
            }
        } finally {
            client.close()
            Files.deleteIfExists(file.toPath())
        }
    }
}
