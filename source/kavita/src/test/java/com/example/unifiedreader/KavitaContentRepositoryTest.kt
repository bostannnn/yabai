package com.example.unifiedreader

import javax.inject.Singleton
import org.junit.Assert.assertTrue
import org.junit.Test

class KavitaContentRepositoryTest {
    @Test
    fun `reader and worker inject a singleton repository`() {
        assertTrue(KavitaContentRepository::class.java.isAnnotationPresent(Singleton::class.java))
    }
}
