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

// Reads android/key.properties, which says where the upload key is, for a live
// release only. Neither that file nor the key is ever in the repository. A live
// release never falls back to the debug key: without the upload key it stops.
fun readUploadKey(): Map<String, String> {
    val tasks = gradle.startParameter.taskNames.map { it.substringAfterLast(":") }
    if (tasks.none { it.matches(Regex("(assemble|bundle|install|package)Live(Release.*)?")) }) return emptyMap()

    val propertiesFile = rootProject.file("key.properties")
    if (!propertiesFile.exists()) {
        throw GradleException(
            "A live release is signed with the upload key, and android/key.properties is missing. See docs/SETUP.md.",
        )
    }
    val badPath = "The storeFile in android/key.properties can't be found. Use / in the path, not \\. See docs/SETUP.md."
    val properties = Properties()
    try {
        propertiesFile.inputStream().use { properties.load(it) }
    } catch (_: IllegalArgumentException) {
        // A Windows path with \u in it.
        throw GradleException(badPath)
    }
    val names = listOf("storeFile", "storePassword", "keyAlias")
    val missing = names.filter { properties.getProperty(it).isNullOrBlank() }
    if (missing.isNotEmpty()) {
        throw GradleException("android/key.properties has no ${missing.joinToString()}. See docs/SETUP.md.")
    }
    val key = names.associateWith { properties.getProperty(it).trim() }
    if (!rootProject.file(key.getValue("storeFile")).isFile) throw GradleException(badPath)
    return key
}
val uploadKey = readUploadKey()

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

    signingConfigs {
        create("upload") {
            storeFile = uploadKey["storeFile"]?.let { rootProject.file(it) }
            storePassword = uploadKey["storePassword"]
            keyAlias = uploadKey["keyAlias"]
            // The key store is PKCS12, which has one password for both.
            keyPassword = storePassword
        }
    }

    // Two apps that install side by side. The DEV name, icon, Firebase file and
    // plain HTTP to a local API are in src/dev, so the live app never has them.
    flavorDimensions += "app"
    productFlavors {
        create("live") {
            dimension = "app"
            // Release builds only: debug and profile builds keep the debug key.
            signingConfig = signingConfigs.getByName("upload")
        }
        create("dev") {
            dimension = "app"
            applicationIdSuffix = ".dev"
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    buildFeatures {
        buildConfig = true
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
