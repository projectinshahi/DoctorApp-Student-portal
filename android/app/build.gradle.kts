import java.util.Properties
import java.io.FileInputStream

// The release (upload) signing key, kept out of the repository: android/key.properties
// points at android/upload-keystore.jks (both git-ignored). A release build
// without it fails (see the check at the bottom) instead of quietly using the
// debug key, which Play rejects. Debug builds don't need it.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.keerthana.dr_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Scheduled notifications use java.time, which older Android versions
        // only have through desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.drskmsacademy.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

// Stop any release build early, with a clear message, when the signing key is
// missing. Only release tasks are checked, so debug builds still work.
gradle.taskGraph.whenReady {
    val releaseTask = Regex("^(assemble|bundle|package|sign)Release.*")
    if (!keystorePropertiesFile.exists() &&
        allTasks.any { it.project == project && releaseTask.matches(it.name) }
    ) {
        throw GradleException(
            "Release signing key not found: ${keystorePropertiesFile.absolutePath} is missing. " +
                "Create android/key.properties (storePassword, keyPassword, keyAlias, storeFile) " +
                "pointing at the upload keystore. See docs/ARCHITECTURE.md (student app release signing)."
        )
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
