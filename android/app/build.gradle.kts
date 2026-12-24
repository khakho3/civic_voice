import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

fun googleMapsApiKeyFromDartDefines(): String? {
    val dartDefines = project.findProperty("dart-defines") as String? ?: return null
    for (encoded in dartDefines.split(",")) {
        val decoded = try {
            String(Base64.getDecoder().decode(encoded), Charsets.UTF_8)
        } catch (_: IllegalArgumentException) {
            null
        } ?: continue

        if (decoded.startsWith("GOOGLE_MAPS_API_KEY=")) {
            return decoded.substringAfter("=").takeIf { it.isNotBlank() }
        }
    }
    return null
}

fun googleMapsApiKeyFromLocalProperties(): String? {
    val propertiesFile = rootProject.file("local.properties")
    if (!propertiesFile.exists()) return null

    val properties = Properties()
    propertiesFile.inputStream().use { properties.load(it) }
    return properties.getProperty("GOOGLE_MAPS_API_KEY")
        ?: properties.getProperty("googleMapsApiKey")
}

android {
    namespace = "com.franzafun.civicvoice"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Permanent once the first build is uploaded to Google Play. Firebase,
        // the Maps key restriction and the SMS hash are all tied to it.
        applicationId = "com.franzafun.civicvoice"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        val googleMapsApiKey =
            (project.findProperty("GOOGLE_MAPS_API_KEY") as String?)
                ?: googleMapsApiKeyFromDartDefines()
                ?: googleMapsApiKeyFromLocalProperties()
                ?: System.getenv("GOOGLE_MAPS_API_KEY")
                ?: ""
        manifestPlaceholders["GOOGLE_MAPS_API_KEY"] = googleMapsApiKey
        buildConfigField(
            "String",
            "GOOGLE_MAPS_API_KEY",
            "\"${googleMapsApiKey.replace("\\", "\\\\").replace("\"", "\\\"")}\"",
        )
    }

    buildFeatures {
        buildConfig = true
    }

    buildTypes {
        release {
            // Existing 1.0.x APKs were distributed with this signing identity.
            // Keep it until a managed release-key migration is planned; changing
            // keys now would force every current tester to uninstall first.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // An APK we hand out ourselves is downloaded as it is, so its native code
    // is compressed (about half the size). Google Play compresses its own
    // downloads, so an app bundle keeps the default, which takes less space on
    // the phone and starts straight from the APK.
    packaging {
        jniLibs {
            useLegacyPackaging =
                gradle.startParameter.taskNames.any { it.contains("assembleRelease") }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
