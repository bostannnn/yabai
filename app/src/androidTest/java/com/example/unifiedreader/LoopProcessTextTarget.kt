package com.example.unifiedreader

import android.app.Activity
import android.os.Bundle

/** Test APK only. The walkthrough never selects a target. Do not read, save, or send intent data. */
class LoopProcessTextTarget : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        finish()
    }
}
