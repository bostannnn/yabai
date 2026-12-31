plugins {
    alias(libs.plugins.yabai.android.library)
    alias(libs.plugins.yabai.android.hilt)
}

android {
    namespace = "com.example.unifiedreader.source.kavita"

    // Use the DSL type as in core:database with android.newDsl=false.
    val testSourceSet = (sourceSets as NamedDomainObjectContainer<*>).getByName("test")
    (testSourceSet as com.android.build.api.dsl.AndroidSourceSet).java.srcDir("src/sharedTest/java")
}

dependencies {
    implementation(project(":source:core"))
    implementation(project(":data:kavita"))
    implementation(project(":data:repository"))
    implementation(project(":core:common"))
    implementation(project(":core:model"))
    implementation(project(":core:database"))
    implementation(project(":core:ui-components"))
    implementation(project(":feature:library"))
    implementation(project(":feature:library-covers"))
    implementation(project(":feature:reader-core"))
    implementation(project(":feature:reader-comics"))
    implementation(project(":feature:reader-epub"))
    implementation(project(":feature:downloads"))
    implementation(project(":feature:lists"))
    implementation(project(":feature:settings"))
    implementation(libs.kotlinx.coroutines.core)
    implementation(libs.ktor.client.core)
    implementation(libs.hilt.android)
    ksp(libs.hilt.compiler)

    testImplementation(libs.junit4)
    testImplementation(libs.androidx.test.core)
    testImplementation(libs.robolectric)
    testImplementation(libs.kotlinx.coroutines.test)
    testImplementation(libs.ktor.client.content.negotiation)
    testImplementation(libs.ktor.client.mock)
    testImplementation(libs.ktor.serialization.kotlinx.json)
}
