import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 서명 키: android/key.properties (gitignore, CI 가 Actions 비밀값으로 만든다)
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.mdefitko.hobbyatlas"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications 가 java.time 을 쓴다 → 옛 안드로이드용 desugaring
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.mdefitko.hobbyatlas"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // 기말 시연판: flutter build apk --dart-define=CLASS_DEMO=true 로 묶으면 다른 앱(.final · 「HA 기말」)으로 깔린다 —
        // 폰의 진짜 Hobby Atlas 를 덮거나 기록을 지우지 않고 나란히 둔다 (docs/final/실기기.md).
        // Flutter 는 dart-define 을 base64 로 묶어 gradle 속성 dart-defines 로 넘긴다
        val classDemo = ((project.findProperty("dart-defines") as String?) ?: "")
            .split(",")
            .filter { it.isNotEmpty() }
            .any { String(Base64.getDecoder().decode(it)) == "CLASS_DEMO=true" }
        if (classDemo) applicationIdSuffix = ".final"
        manifestPlaceholders["appLabel"] = if (classDemo) "HA 기말" else "Hobby Atlas"
    }

    // 폰은 전부 arm64 — 플러그인(ML Kit · LiteRT)이 가져오는 x86_64 · armeabi-v7a 네이티브 라이브러리(약 40 MB)를 넣지 않는다
    // (defaultConfig.ndk.abiFilters 는 Flutter 플러그인이 덮어써서 듣지 않았다 → 묶을 때 뺀다)
    packaging {
        jniLibs {
            excludes += listOf("lib/x86_64/**", "lib/x86/**", "lib/armeabi-v7a/**")
        }
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // 같은 키로 서명해야 새 버전을 덮어 설치할 수 있다 (지우고 다시 깔면 기기 기록이 사라짐)
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // ML Kit 등 플러그인이 가리키는 넣지 않은 모델 클래스 (proguard-rules.pro)
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // 사진 글자 읽기 (google_mlkit_text_recognition, lib/ocr/text_reader_io.dart): 라틴 모델은 플러그인이 넣고,
    // 일본어(상자 글자) · 한국어(한글 스크린숏) 모델은 여기서 앱에 함께 넣는다 — 기기 안에서 바로 · 인터넷 없이.
    // 크기: 모델 하나에 arm64 기준 약 4 MB (라틴 + 일본어 + 한국어 ≈ +12 MB)
    implementation("com.google.mlkit:text-recognition-japanese:16.0.1")
    implementation("com.google.mlkit:text-recognition-korean:16.0.1")
}
