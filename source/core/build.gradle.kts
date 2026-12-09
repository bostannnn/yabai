plugins {
    alias(libs.plugins.yabai.android.library)
}

android {
    namespace = "com.example.unifiedreader.source.core"
}

dependencies {
    api(project(":core:model"))
    api(project(":data:repository"))
    api(project(":feature:settings"))
    api(libs.kotlinx.coroutines.core)
    implementation(libs.hilt.android)

    testImplementation(libs.junit4)
    testImplementation(libs.kotlinx.coroutines.test)
}
