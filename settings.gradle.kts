pluginManagement {
    includeBuild("build-logic")
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
plugins {
    id("org.gradle.toolchains.foojay-resolver-convention") version "1.0.0"
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "yabai"

include(
    ":app",
    ":core:common",
    ":core:ui-theme",
    ":core:ui-components",
    ":core:model",
    ":core:network",
    ":core:database",
    ":data:kavita",
    ":data:grimmory",
    ":data:bookorbit",
    ":data:repository",
    ":source:core",
    ":source:grimmory",
    ":source:bookorbit",
    ":source:kavita",
    ":feature:library",
    ":feature:library-covers",
    ":feature:reader-preferences",
    ":feature:reader-core",
    ":feature:reader-comics",
    ":feature:reader-pdf",
    ":feature:reader-epub",
    ":feature:downloads",
    ":feature:journal",
    ":feature:annotations",
    ":feature:lists",
    ":feature:library-shelves",
    ":feature:navigation",
    ":feature:settings",
    ":feature:updates",
    ":feature:translation",
)
