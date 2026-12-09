plugins {
    alias(libs.plugins.yabai.android.library)
    alias(libs.plugins.yabai.android.hilt)
}

android {
    namespace = "com.example.unifiedreader.source.stump"
}

dependencies {
    implementation(project(":source:core"))
    implementation(project(":data:stump"))
    implementation(project(":data:repository"))
    implementation(project(":core:common"))
    implementation(project(":core:model"))
    implementation(project(":feature:library-covers"))
    implementation(project(":feature:reader-core"))
    implementation(project(":feature:reader-comics"))
    implementation(project(":feature:settings"))
    implementation(libs.kotlinx.coroutines.core)
    implementation(libs.ktor.client.core)
    implementation(libs.hilt.android)
    ksp(libs.hilt.compiler)

    testImplementation(libs.junit4)
    testImplementation(libs.androidx.test.core)
    testImplementation(libs.robolectric)
    testImplementation(libs.kotlinx.coroutines.test)
}
