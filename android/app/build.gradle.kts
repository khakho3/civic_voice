import java.net.URI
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

fun dartDefine(name: String): String? {
    val dartDefines = project.findProperty("dart-defines") as String? ?: return null
    for (encoded in dartDefines.split(",")) {
        val decoded = try {
            String(Base64.getDecoder().decode(encoded), Charsets.UTF_8)
        } catch (_: IllegalArgumentException) {
            null
        } ?: continue

        if (decoded.startsWith("$name=")) {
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

// Stops a build that would give the wrong app, or a DEV app that uses the live
// API or the live Firebase project.
fun checkFlavor() {
    val tasks = gradle.startParameter.taskNames.map { it.substringAfterLast(":") }
    if (tasks.any { it.matches(Regex("(assemble|bundle|install)(Debug|Profile|Release)?")) }) {
        throw GradleException(
            "Say which app to build: --flavor dev for local work, --flavor live for a release. See docs/SETUP.md.",
        )
    }
    if (tasks.none { it.matches(Regex("(assemble|bundle|install)Dev.*")) }) return

    if (!file("src/dev/google-services.json").exists()) {
        throw GradleException(
            "The DEV app needs android/app/src/dev/google-services.json. Ask Francis for it. See docs/SETUP.md.",
        )
    }
    val apiHost = dartDefine("API_BASE_URL")?.let { runCatching { URI(it.trim()).host }.getOrNull() }
    if (apiHost == null) {
        throw GradleException(
            "The DEV app needs your local API: --dart-define=API_BASE_URL=http://10.0.2.2:4000. See docs/SETUP.md.",
        )
    }
    if (apiHost.equals("api.civicvoice.eraaxis.com", ignoreCase = true)) {
        throw GradleException("The DEV app never uses the live API. Give the address of your local one.")
    }
}
checkFlavor()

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
                ?: dartDefine("GOOGLE_MAPS_API_KEY")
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

    // Two apps that install side by side. The DEV name, icon, Firebase file and
    // plain HTTP to a local API are in src/dev, so the live app never has them.
    flavorDimensions += "app"
    productFlavors {
        create("live") { dimension = "app" }
        create("dev") {
            dimension = "app"
            applicationIdSuffix = ".dev"
        }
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
                gradle.startParameter.taskNames.any { it.matches(Regex(".*assemble(Live|Dev)Release")) }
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
