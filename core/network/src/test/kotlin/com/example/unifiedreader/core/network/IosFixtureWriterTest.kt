package com.example.unifiedreader.core.network

import java.io.File
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Opt-in oracle data: every output is computed by the production URL resolver. */
class IosFixtureWriterTest {
    @Test
    fun sameOriginUrls() {
        val path = System.getenv("YABAI_IOS_FIXTURES_DIR")
        assumeTrue("Set YABAI_IOS_FIXTURES_DIR to emit iOS oracle fixtures", !path.isNullOrBlank())
        val directory = File(requireNotNull(path))
        check(directory.isDirectory || directory.mkdirs()) { "Cannot create fixture directory: $directory" }

        // Lists and JSON builders preserve insertion order, including across JVM runs.
        val cases = fixtureBases.flatMap { (baseName, baseUrl) ->
            fixtureUrls.map { (urlName, url) ->
                fixtureCase("$baseName / $urlName", url, baseUrl)
            }
        }
        check(cases.map { it.getValue("name") }.distinct().size == cases.size) { "Duplicate fixture case name" }
        val document = buildJsonObject {
            put("functions", buildJsonObject {
                put("resolveSameOriginUrl", JsonArray(cases))
            })
        }
        File(directory, "same-origin-urls.json").writeText(document.toString() + "\n", Charsets.UTF_8)
    }
}

private fun fixtureCase(name: String, url: String, baseUrl: String) = buildJsonObject {
    put("name", name)
    put("input", buildJsonObject {
        put("url", url)
        put("baseUrl", baseUrl)
    })
    val result = url.resolveSameOriginUrl(baseUrl)
    put("output", result?.let { JsonPrimitive(it) } ?: JsonNull)
}

private val fixtureBases = listOf(
    "LAN server" to "http://192.168.50.60:5000",
    "LAN server with trailing slash" to "http://192.168.50.60:5000/",
    "HTTPS server" to "https://books.example",
    "Reverse proxy subpath" to "https://books.example/kavita",
    "Reverse proxy subpath with trailing slash" to "https://books.example/kavita/",
    "Mixed case NAS host" to "http://NAS.local:5000",
    "IPv6 server" to "http://[fd00::1]:5000",
    "Localhost with explicit default port" to "http://localhost:80",
)

private val fixtureUrls = listOf(
    // All URL inputs from SameOriginUrlsTest, crossed with every base above.
    "Root relative image" to "/api/image/1",
    "Relative image" to "api/image/1",
    "Absolute LAN cover" to "http://192.168.50.60:5000/cover.jpg",
    "Uppercase HTTP scheme" to "HTTP://192.168.50.60:5000/cover.jpg",
    "Explicit HTTPS default port" to "https://books.example:443/c.jpg",
    "Other host" to "http://evil.example/cover.jpg",
    "Other LAN port" to "http://192.168.50.60:6060/cover.jpg",
    "Other LAN scheme" to "https://192.168.50.60:5000/cover.jpg",
    "Protocol relative other host" to "//evil.example/cover.jpg",
    "Invalid space in host" to "http://exa mple/",
    "Relative cover" to "cover.jpg",
    "Current directory image" to "./api/image/1",
    "Parent directory image" to "../api/image/1",
    "Internal parent segment" to "api/../cover.jpg",
    "Root path with dot segments" to "/api/./image/../cover.jpg",
    "Image with query" to "/api/image/1?apiKey=abc&page=2",
    "Image with fragment" to "api/image/1#preview",
    "Image with query and fragment" to "/api/image/1?apiKey=abc&page=2#preview",
    "Percent encoded space" to "/api/My%20Book.jpg",
    "Percent encoded slash" to "/api/series%2Fcover.jpg",
    "Invalid raw space in path" to "/api/My Book.jpg",
    "Cyrillic path" to "/api/книга.jpg",
    "Implicit HTTPS default port" to "https://books.example/c.jpg",
    "Uppercase HTTPS scheme" to "HTTPS://books.example/cover.jpg",
    "Uppercase HTTPS host" to "https://BOOKS.EXAMPLE/cover.jpg",
    "Uppercase HTTPS origin with default port" to "HTTPS://BOOKS.EXAMPLE:443/cover.jpg",
    "Explicit HTTP default port" to "http://localhost:80/cover.jpg",
    "Implicit HTTP default port" to "http://localhost/cover.jpg",
    "Uppercase localhost origin" to "HTTP://LOCALHOST/cover.jpg",
    "HTTP on HTTPS host" to "http://books.example/cover.jpg",
    "Other HTTPS port" to "https://books.example:8443/cover.jpg",
    "Lowercase NAS host" to "http://nas.local:5000/cover.jpg",
    "Mixed case NAS host" to "http://NAS.local:5000/cover.jpg",
    "Absolute IPv6 cover" to "http://[fd00::1]:5000/cover.jpg",
    "Protocol relative HTTPS host" to "//books.example/cover.jpg",
    "Protocol relative LAN server" to "//192.168.50.60:5000/cover.jpg",
    "Protocol relative NAS host" to "//nas.local:5000/cover.jpg",
    "Protocol relative IPv6 server" to "//[fd00::1]:5000/cover.jpg",
    "Empty URL" to "",
    "Query only" to "?only=query",
    "Fragment only" to "#only-fragment",
    "Mailto scheme" to "mailto:a@b.c",
    "Data image scheme" to "data:image/png;base64,AAAA",
    "JavaScript scheme" to "javascript:alert(1)",
    "Opaque HTTP URL" to "http:cover.jpg",
    "User info on LAN server" to "http://user:pass@192.168.50.60:5000/cover.jpg",
    "User info on other host" to "http://user:pass@evil.example/cover.jpg",
    "Root slash only" to "/",
)
