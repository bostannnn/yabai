package com.example.unifiedreader.feature.reader.epub

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class EpubSpineOrdinalsTest {
    private val path = "OPS/package.opf"

    @Test
    fun containerAndNonLinearItemCountInPackageOrder() {
        val container = """
            <container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
                <rootfiles><rootfile full-path="$path"/></rootfiles>
            </container>
        """.trimIndent()
        assertEquals(path, epubPackagePath(container.toByteArray()))
        val ordinals = epubSpineOrdinals(path, packageDocument())
        assertEquals(mapOf("OPS/a.xhtml" to 1, "notes.xhtml" to 2, "OPS/Text/b page.xhtml" to 3), ordinals)
        assertEquals("/6/6!", epubSpinePrefix(ordinals["OPS/Text/b page.xhtml"]))
    }

    @Test
    fun repeatedHrefHasNoOrdinalEvenUnderADifferentManifestId() {
        val ordinals = epubSpineOrdinals(path, packageDocument("""<itemref idref="again"/>"""))
        assertNull(ordinals["OPS/a.xhtml"])
        assertEquals(3, ordinals["OPS/Text/b page.xhtml"])
    }

    @Test
    fun missingContainerGivesNoPackageOrSpine() {
        assertNull(epubPackagePath(null))
        assertEquals(emptyMap<String, Int>(), epubSpineOrdinals(path, null))
    }

    private fun packageDocument(extra: String = "") = """
        <package xmlns="http://www.idpf.org/2007/opf">
            <manifest>
                <item id="b" href="Text/b%20page.xhtml"/>
                <item id="aux" href="../notes.xhtml"/>
                <item id="a" href="a.xhtml"/>
                <item id="again" href="./a.xhtml"/>
            </manifest>
            <spine><itemref idref="a"/><itemref idref="aux" linear="no"/><itemref idref="b"/>$extra</spine>
        </package>
    """.trimIndent().toByteArray()
}
