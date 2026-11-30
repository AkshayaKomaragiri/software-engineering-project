import java.net.URI
import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val authRedirect = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",")
    .filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
    .lastOrNull { it.startsWith("SUPABASE_AUTH_REDIRECT_URL=") }
    ?.substringAfter("=")
    ?.trim()
    ?.takeIf { it.startsWith("https://") }
    ?.let { URI(it) }

android {
    namespace = "com.example.rep_rank"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.rep_rank"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (authRedirect != null) {
        require(
            authRedirect.host?.contains(".") == true && authRedirect.port == -1 &&
                authRedirect.rawUserInfo == null && authRedirect.rawQuery == null &&
                authRedirect.rawFragment == null &&
                Regex("/[A-Za-z0-9/_-]+").matches(authRedirect.rawPath.orEmpty())
        ) { "Android release needs an HTTPS auth callback with an exact path." }
        sourceSets.getByName("release").manifest.srcFile("src/authAppLink/AndroidManifest.xml")
    }

    buildTypes {
        release {
            if (authRedirect != null) {
                manifestPlaceholders["authCallbackHost"] = authRedirect.host
                manifestPlaceholders["authCallbackPath"] = authRedirect.rawPath
            }
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
