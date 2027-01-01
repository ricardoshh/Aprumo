import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A chave fica fora do projeto. Sem ela, usa a de teste.
val pastaChave = File(System.getProperty("user.home"), "Aprumo-chave")
val chave = Properties().apply {
    val f = File(pastaChave, "key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.ricardo.aprumo"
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
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.ricardo.aprumo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (chave.containsKey("storePassword")) create("aprumo") {
            storeFile = File(pastaChave, "aprumo.jks")
            storePassword = chave.getProperty("storePassword")
            keyAlias = chave.getProperty("keyAlias")
            keyPassword = chave.getProperty("keyPassword")
        }
    }

    // No APK so de 64 bits, tira as sobras de outros tipos: sem isso ele
    // instalaria num celular de 32 bits e fecharia ao abrir.
    if (project.findProperty("target-platform") == "android-arm64") {
        packaging {
            jniLibs {
                excludes += listOf("lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("aprumo") ?: signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
