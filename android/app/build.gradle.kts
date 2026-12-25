import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------------------------------------------------------------------
// Release signing
// Real credentials live ONLY in `android/key.properties` (git-ignored).
// See RELEASE_HANDOFF.md for the exact file format. Release builds FAIL FAST
// when it is missing, so a debug-signed bundle can never be uploaded or burned
// as a Shorebird release by accident.
// ---------------------------------------------------------------------------
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.thecoreapps.team_ar"
    compileSdk = 36
    ndkVersion = "29.0.13599879"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.thecoreapps.team_ar"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

// Refuse to produce a store/Shorebird release artifact without the real keystore.
// Escape hatch for local smoke tests only: set env ALLOW_DEBUG_SIGNING=true
// (and then DO NOT upload the result anywhere).
gradle.taskGraph.whenReady {
    val buildsReleaseArtifact = allTasks.any {
        it.path.startsWith(":app:") &&
            (it.name == "bundleRelease" || it.name == "assembleRelease")
    }
    val debugSigningAllowed = System.getenv("ALLOW_DEBUG_SIGNING") == "true"
    if (buildsReleaseArtifact && !hasReleaseKeystore && !debugSigningAllowed) {
        throw GradleException(
            "android/key.properties is missing. Release builds must be signed with the " +
                "real upload keystore (see RELEASE_HANDOFF.md). " +
                "For a throw-away local test only: ALLOW_DEBUG_SIGNING=true"
        )
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
