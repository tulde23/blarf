plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.blarf.app"
    compileSdk = 37

    defaultConfig {
        applicationId = "com.blarf.app"
        // 29 (Android 10) is the first version where saving a photo needs no storage permission.
        minSdk = 29
        targetSdk = 36
        versionCode = 1
        versionName = "1.0.0"
        // MediaPipe's native library comes for every CPU; phones are ARM, the emulator is x86_64.
        ndk { abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64") }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { compose = true }

    // The models are mapped straight out of the APK.
    androidResources { noCompress += listOf("task", "tflite") }
}

// MediaPipe ships with a usage logger that uploads to Google through these libraries. Blarf sends
// nothing anywhere, so they're left out, and src/main/java/com/google/android/datatransport has
// do-nothing stand-ins for the few classes MediaPipe's logger calls. LiteRT-LM is for language
// models; the face landmarker doesn't use it.
configurations.configureEach {
    exclude(group = "com.google.android.datatransport")
    exclude(group = "com.google.firebase")
    exclude(module = "litertlm-android")
}

dependencies {
    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.activity:activity-compose:1.11.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.9.4")
    implementation(platform("androidx.compose:compose-bom:2026.09.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.exifinterface:exifinterface:1.4.1")
    implementation("androidx.camera:camera-camera2:1.6.2")
    implementation("androidx.camera:camera-lifecycle:1.6.2")
    implementation("com.google.mediapipe:tasks-vision:1.4.0")
    // Runs the model that finds a pet's eyes and nose. (ONNX Runtime is no good here: it's far
    // bigger, and its library adds internet access and telemetry to the app.)
    implementation("com.google.ai.edge.litert:litert:1.4.1")
}
