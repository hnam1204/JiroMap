plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.bump.tracker.client"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.bump.tracker.client"
        // MapLibre requires minSdk >= 21
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    buildTypes {
        release {
            val keystorePath = System.getenv("JIROMAP_KEYSTORE_PATH")
            val keystorePassword = System.getenv("JIROMAP_KEYSTORE_PASSWORD")
            val keyAlias = System.getenv("JIROMAP_KEY_ALIAS")
            val keyPassword = System.getenv("JIROMAP_KEY_PASSWORD")
            if (keystorePath.isNullOrBlank() || keystorePassword.isNullOrBlank() ||
                keyAlias.isNullOrBlank() || keyPassword.isNullOrBlank()) {
                throw GradleException("Production Android signing variables are required")
            }
            signingConfigs.create("release") {
                storeFile = file(keystorePath)
                storePassword = keystorePassword
                this.keyAlias = keyAlias
                this.keyPassword = keyPassword
            }
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
