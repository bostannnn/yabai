plugins {
    alias(libs.plugins.yabai.android.library)
}

android {
    namespace = "com.example.unifiedreader.source.core"
}

dependencies {
    api(project(":core:database"))
    api(project(":feature:library"))
    api(project(":feature:library-covers"))
    api(project(":feature:reader-core"))
    api(project(":feature:reader-comics"))
    api(project(":feature:downloads"))
    testImplementation(libs.androidx.test.core)
    testImplementation(libs.robolectric)
    api(project(":core:model"))
    api(project(":data:repository"))
    api(project(":feature:settings"))
    api(libs.kotlinx.coroutines.core)
    implementation(libs.hilt.android)

    testImplementation(libs.junit4)
    testImplementation(libs.kotlinx.coroutines.test)
}
