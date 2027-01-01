import groovy.json.JsonSlurper

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase's project values (notifications). The file comes from the GitHub
// secret GOOGLE_SERVICES_JSON and is never in the repository; without it the
// app builds and works, only its notifications stay off.
val firebase: Map<String, String> = file("google-services.json").takeIf { it.exists() }?.let { f ->
    val o = JsonSlurper().parse(f) as Map<*, *>
    val project = o["project_info"] as Map<*, *>
    val client = (o["client"] as List<*>).map { it as Map<*, *> }.firstOrNull { c ->
        val info = (c["client_info"] as Map<*, *>)["android_client_info"] as Map<*, *>?
        info?.get("package_name") == "app.tirlink"
    } ?: error("google-services.json has no Android app named app.tirlink")
    mapOf(
        "google_app_id" to (client["client_info"] as Map<*, *>)["mobilesdk_app_id"].toString(),
        "google_api_key" to ((client["api_key"] as List<*>).first() as Map<*, *>)["current_key"].toString(),
        "gcm_defaultSenderId" to project["project_number"].toString(),
        "project_id" to project["project_id"].toString(),
    )
} ?: emptyMap()

android {
    namespace = "app.tirlink"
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
        // The stores' permanent id (owner, 26.12.2026). It can never change after publishing.
        applicationId = "app.tirlink"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        firebase.forEach { (name, value) -> resValue("string", name, value) }
    }

    buildTypes {
        release {
            // Test files only: Google Play needs the store's own key (a later
            // step; the key itself never goes into this repository).
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("com.google.firebase:firebase-messaging:26.0.3")
}

flutter {
    source = "../.."
}
