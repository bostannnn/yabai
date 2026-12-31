plugins {
    alias(libs.plugins.yabai.jvm.library)
}

dependencies {
    implementation(libs.kotlinx.coroutines.core)

    testImplementation(libs.junit4)
}

// Rule tests scan production Kotlin across modules. SharedServerFakesRuleTest also scans test fixtures.
tasks.withType<Test>().configureEach {
    inputs.files(
        rootDir.resolve("settings.gradle.kts"),
        fileTree(rootDir) {
            include("app/src/main/**/*.kt", "core/*/src/main/**/*.kt", "data/*/src/main/**/*.kt")
            include("feature/*/src/main/**/*.kt", "source/*/src/main/**/*.kt")
            for (module in listOf("app", "source/kavita", "source/grimmory")) {
                include("$module/src/test/**/*.kt", "$module/src/sharedTest/**/*.kt", "$module/src/androidTest/**/*.kt")
            }
        },
    ).withPathSensitivity(PathSensitivity.RELATIVE)
}
