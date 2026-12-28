import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The values given to Flutter with --dart-define or --dart-define-from-file.
val dartDefines: Map<String, String> =
    (project.findProperty("dart-defines") as String? ?: "")
        .split(",")
        .filter { it.isNotEmpty() }
        .map { String(Base64.getDecoder().decode(it)).split("=", limit = 2) }
        .filter { it.size == 2 }
        .associate { it[0] to it[1] }

android {
    namespace = "com.fixmate.fix_mate"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.fixmate.fix_mate"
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

        // Android must know the Firebase project before Flutter starts, or
        // notifications could not be shown while the app is closed.
        if (dartDefines["BACKEND_MODE"] == "firebase" &&
            dartDefines["FIREBASE_USE_EMULATORS"] != "true"
        ) {
            mapOf(
                "google_app_id" to "FIREBASE_APP_ID_ANDROID",
                "google_api_key" to "FIREBASE_API_KEY_ANDROID",
                "gcm_defaultSenderId" to "FIREBASE_MESSAGING_SENDER_ID",
                "project_id" to "FIREBASE_PROJECT_ID",
                "google_storage_bucket" to "FIREBASE_STORAGE_BUCKET",
            ).forEach { (name, define) ->
                dartDefines[define]?.takeIf { it.isNotEmpty() }?.let {
                    resValue("string", name, it)
                }
            }
        }
    }

    buildTypes {
        release {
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
