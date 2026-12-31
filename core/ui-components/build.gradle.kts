plugins {
    alias(libs.plugins.yabai.android.library)
    alias(libs.plugins.yabai.android.compose)
}

android {
    namespace = "com.example.unifiedreader.core.ui.components"
}

dependencies {
    implementation(project(":core:ui-theme"))
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.ui)
    implementation(libs.haze)

    testImplementation(libs.junit4)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation("androidx.compose.ui:ui-test-junit4")
    androidTestImplementation(libs.androidx.test.ext.junit)
    androidTestImplementation(libs.androidx.test.espresso.core)
    androidTestImplementation(libs.androidx.activity.compose)
    debugImplementation("androidx.compose.ui:ui-test-manifest")
}

// The UI rules scan feature and app sources. ReuseIndexRuleTest also reads the index and its
// linked production and test files. `-PupdateDesignBaselines` rewrites the baselines.
val updateDesignBaselines = providers.gradleProperty("updateDesignBaselines").isPresent
tasks.withType<Test>().configureEach {
    inputs.files(
        rootDir.resolve("docs/REUSE.md"),
        fileTree(rootDir) {
            include("app/src/main/**/*.kt", "core/*/src/main/**/*.kt", "data/*/src/main/**/*.kt")
            include("feature/*/src/main/**/*.kt", "source/*/src/main/**/*.kt")
            include("app/src/test/**/*.kt", "app/src/sharedTest/**/*.kt")
            include("feature/journal/src/test/**/*.kt", "data/bookorbit/src/test/**/*.kt", "source/bookorbit/src/test/**/*.kt")
            include("source/kavita/src/sharedTest/**/*.kt", "source/grimmory/src/sharedTest/**/*.kt")
        },
        fileTree(projectDir.resolve("src/test/design-baselines")),
    ).withPathSensitivity(PathSensitivity.RELATIVE)
    inputs.property("updateDesignBaselines", updateDesignBaselines)
    systemProperty("updateDesignBaselines", updateDesignBaselines.toString())
}
