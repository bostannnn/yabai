import org.gradle.api.Plugin
import org.gradle.api.Project

/** Hilt processing for Android modules; plugin versions are supplied by the root build. */
class AndroidHiltConventionPlugin : Plugin<Project> {
    override fun apply(target: Project) = with(target) {
        pluginManager.apply("com.google.devtools.ksp")
        pluginManager.apply("com.google.dagger.hilt.android")
    }
}
