import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) load(FileInputStream(file))
}

android {
    namespace = "com.fajar.analisis_market"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.fajar.analisis_market"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "EWF PipSim"
    }

    // Dua varian dari satu kode:
    //   public   -> APK untuk nasabah/penguji (masa uji 30 hari berlaku)
    //   internal -> APK untuk karyawan (tanpa masa uji; wajib dibangun dengan
    //               --dart-define=INTERNAL=true)
    // applicationId internal diberi akhiran ".qa" supaya bisa terpasang
    // berdampingan dengan APK publik di HP yang sama.
    flavorDimensions += "mode"
    productFlavors {
        create("public") {
            dimension = "mode"
        }
        create("internal") {
            dimension = "mode"
            applicationIdSuffix = ".qa"
            manifestPlaceholders["appLabel"] = "EWF PipSim (Internal)"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
