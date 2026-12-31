package com.example.unifiedreader

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test

class IdentityBoxTest {
    @Test
    fun `equal lists with distinct identities make different keys`() {
        val first = arrayListOf("book")
        val second = ArrayList(first)

        assertEquals(first, second)
        assertNotEquals(IdentityBox(first), IdentityBox(second))
    }

    @Test
    fun `boxes of the same list keep its identity hash even when its contents change`() {
        val items = arrayListOf("book")
        val key = IdentityBox(items)
        val hash = System.identityHashCode(items)

        assertEquals(hash, key.hashCode())
        items.add("another")
        assertEquals(key, IdentityBox(items))
        assertEquals(hash, key.hashCode())
    }
}
