package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.core.model.runSuspendCatching
import java.net.URI
import javax.xml.parsers.DocumentBuilderFactory
import org.readium.r2.shared.publication.Publication
import org.readium.r2.shared.util.RelativeUrl
import org.w3c.dom.Element

/** Readium drops non-linear resources from readingOrder. Only the package knows the CFI steps. */
internal suspend fun Publication.readSpineOrdinals(): Map<String, Int> = runSuspendCatching {
    val path = epubPackagePath(readPackageResource("META-INF/container.xml"))
    if (path == null) emptyMap() else epubSpineOrdinals(path, readPackageResource(path))
}.getOrDefault(emptyMap())

private suspend fun Publication.readPackageResource(path: String): ByteArray? {
    val url = RelativeUrl(URI(null, null, path, null).toASCIIString()) ?: return null
    return get(url)?.read()?.getOrNull()
}

internal fun epubPackagePath(container: ByteArray?): String? =
    container.xmlRoot("container")?.childrenNamed("rootfiles")?.singleOrNull()
        ?.childrenNamed("rootfile")?.singleOrNull()?.getAttribute("full-path")
        ?.let { epubResourcePath(it) }

internal fun epubSpineOrdinals(path: String, packageXml: ByteArray?): Map<String, Int> {
    val root = packageXml.xmlRoot("package") ?: return emptyMap()
    val manifest = root.childrenNamed("manifest").singleOrNull()?.childrenNamed("item").orEmpty()
        .groupBy { it.getAttribute("id") }
    val refs = root.childrenNamed("spine").singleOrNull()?.childrenNamed("itemref").orEmpty()
    val ordinals = mutableMapOf<String, Int>()
    val repeated = mutableSetOf<String>()
    refs.forEachIndexed { index, ref ->
        val id = ref.getAttribute("idref")
        val item = manifest[id]?.singleOrNull()?.takeIf { id.isNotBlank() }
        val href = item?.getAttribute("href")?.takeIf(String::isNotBlank)?.let { epubResourcePath(it, path) }
        if (href != null && ordinals.put(href, index + 1) != null) repeated += href
    }
    return ordinals - repeated
}

/** Resolve package-relative paths, preserving case and '+' and treating escaped spaces alike. */
internal fun epubResourcePath(href: String, base: String = ""): String? = runCatching {
    val uri = URI(base.replace(" ", "%20")).resolve(href.replace(" ", "%20")).normalize()
    uri.path?.removePrefix("/")?.takeIf {
        !uri.isAbsolute && uri.authority == null && it.isNotBlank() && !it.startsWith("../")
    }
}.getOrNull()

private fun ByteArray?.xmlRoot(name: String): Element? = runCatching {
    val bytes = this ?: return@runCatching null
    if ("<!DOCTYPE" in bytes.toString(Charsets.UTF_8)) return@runCatching null
    DocumentBuilderFactory.newInstance().hardenedForBookPages().newDocumentBuilder()
        .parse(bytes.inputStream()).documentElement?.takeIf { it.localName == name }
}.getOrNull()

private fun Element.childrenNamed(name: String): List<Element> =
    (0 until childNodes.length).mapNotNull { childNodes.item(it) as? Element }.filter { it.localName == name }
