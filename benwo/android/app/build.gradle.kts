import java.util.Properties

// 正式签名：android/key.properties + 签名文件（都不进仓库，自己保存好；以后更新 App 必须用同一个签名）
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.benwo.benwo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.benwo.benwo"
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
        // 本地大脑（Gemma 4）只能在 64 位的手机上跑；只打包 arm64，安装包也小一些
        // 平时只打 arm64；模拟器测试用 BENWO_ABI=x86_64
        ndk { abiFilters += listOf(System.getenv("BENWO_ABI") ?: "arm64-v8a") }
    }

    testOptions { unitTests { isIncludeAndroidResources = true } }

    // 图片识别小模型要直接从安装包里读，不能压缩
    androidResources { noCompress += listOf("tflite") }

    // 只要 64 位手机用的库（大模型运行库自带了别的架构，去掉能省 30MB）
    packaging { jniLibs { excludes += listOf("lib/x86_64/**", "lib/armeabi-v7a/**", "lib/x86/**", "lib/arm64-v8a/**") - "lib/${System.getenv("BENWO_ABI") ?: "arm64-v8a"}/**" } }

    signingConfigs {
        if (keyProps.getProperty("storeFile") != null) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // 有 key.properties 就用正式签名，没有就用调试签名（只能自己测试用）
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            // 不压缩代码：压缩会把 WorkManager 数据库的构造方法删掉，正式版一打开就崩（2.0.0 到 3.0.1 都是这样）；
            // 本地大脑的库从 C++ 按名字找类，改了名字也会出错。大几 MB，换来稳
            isMinifyEnabled = false
            isShrinkResources = false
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
    // 谷歌的手机端大模型运行库：跑 Gemma 4（本地大脑），也带了跑图片小模型用的 LiteRT
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.20.1")

    // 原生逻辑的单元测试（在电脑上模拟安卓运行）
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.18.1") {
        // 画图用的原生库很大，只有要截图（设了 ROAD_SHOTS）时才下载
        if (System.getenv("ROAD_SHOTS") == null) exclude(group = "org.robolectric", module = "nativeruntime-dist-compat")
    }
    testImplementation("androidx.test:core:1.6.1")
}
