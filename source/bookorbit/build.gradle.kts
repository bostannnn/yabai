plugins {
    alias(libs.plugins.yabai.android.library)
    alias(libs.plugins.yabai.android.hilt)
}

android {
    namespace = "com.example.unifiedreader.source.bookorbit"
    sourceSets {
        getByName("test") {
            resources.directories.add(rootProject.file("data/bookorbit/src/test/resources").path)
        }
    }
}

dependencies {
    implementation(project(":source:core"))
    implementation(project(":data:bookorbit"))
    implementation(project(":data:repository"))
    implementation(project(":core:model"))
    implementation(project(":core:common"))
    implementation(project(":feature:reader-comics"))
    implementation(project(":core:network"))
    implementation(project(":feature:annotations"))
    implementation(project(":feature:lists"))
    implementation(project(":feature:library"))
    implementation(project(":feature:library-covers"))
    implementation(project(":feature:reader-core"))
    implementation(project(":feature:downloads"))
    implementation(project(":feature:settings"))
    implementation(libs.kotlinx.coroutines.core)
    implementation(libs.ktor.client.core)
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.hilt.android)
    ksp(libs.hilt.compiler)

    testImplementation(project(":feature:journal"))
    testImplementation(libs.junit4)
    testImplementation(libs.ktor.client.mock)
    testImplementation(libs.androidx.test.core)
    testImplementation(libs.robolectric)
    testImplementation(libs.kotlinx.coroutines.test)
}
