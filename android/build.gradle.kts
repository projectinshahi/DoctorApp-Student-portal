allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// Some plugins are still built for an old Android version and fail the
// build. This raises any plugin below 36 to 36. The app itself is untouched.
subprojects {
    afterEvaluate {
        if (project.name != "app") {
            val androidExt = extensions.findByName("android")
            if (androidExt != null) {
                try {
                    val current = androidExt.javaClass
                        .getMethod("getCompileSdk")
                        .invoke(androidExt) as? Int ?: 0
                    if (current < 36) {
                        androidExt.javaClass
                            .getMethod("setCompileSdk", java.lang.Integer::class.java)
                            .invoke(androidExt, 36)
                    }
                } catch (e: Exception) {
                    println("Could not raise compileSdk for ${project.name}: ${e.message}")
                }
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}