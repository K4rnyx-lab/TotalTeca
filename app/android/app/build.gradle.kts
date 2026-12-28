// Android de TotalTeca: se compila con Flutter 3.32.8 (ver compat_android/LEEME.md), la última versión que admite
// Android 5.0 (API 21), para las tabletas Galaxy Note 10.1 2014 con Android 5.1.1.
plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "es.k4rnyx.totalteca"
    compileSdk = flutter.compileSdkVersion
    // NDK r28: alinea las bibliotecas a 16 KB (móviles nuevos con Android 15+) y sigue admitiendo Android 5.0.
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "es.k4rnyx.totalteca"
        minSdk = 21
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // 32 bits (Galaxy Note 10.1 2014) y 64 bits (móviles y tabletas actuales).
        ndk {
            abiFilters += listOf("armeabi-v7a", "arm64-v8a")
        }
        // Núcleo de TotalTeca (core/): libtotalteca.so, que la app abre con dart:ffi.
        externalNativeBuild {
            cmake {
                arguments += listOf("-DTT_SOLO_BIBLIOTECA=ON", "-DANDROID_STL=c++_shared")
                targets += listOf("totalteca")
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("../../../core/CMakeLists.txt")
            version = "3.31.6"
        }
    }

    // Firma oficial: la clave propia (secretos ANDROID_KEYSTORE y ANDROID_KEYSTORE_PASSWORD de GitHub) llega en
    // las variables TT_KEYSTORE (ruta del .jks) y TT_KEYSTORE_PASSWORD. Sin ellas (APK de prueba), firma de depuración.
    val almacen = System.getenv("TT_KEYSTORE")
    val claveAlmacen = System.getenv("TT_KEYSTORE_PASSWORD")
    val firmaOficial = !almacen.isNullOrBlank() && !claveAlmacen.isNullOrBlank() && file(almacen).exists()
    signingConfigs {
        if (firmaOficial) {
            create("oficial") {
                storeFile = file(almacen!!)
                storePassword = claveAlmacen
                keyAlias = "totalteca"
                keyPassword = claveAlmacen
                storeType = "PKCS12"
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (firmaOficial) "oficial" else "debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // FileProvider: la cámara guarda la foto en la caché de TotalTeca.
    implementation("androidx.core:core:1.13.1")
    // Leer el texto de las fotos de los discos (parte trasera y portada), con el modelo dentro de la APK.
    implementation("com.google.mlkit:text-recognition:16.0.1")
}
