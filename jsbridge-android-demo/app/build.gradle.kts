plugins {
    id("com.android.application")
    kotlin("android")
}

android {
    namespace = "io.github.joniexu.jsbridgedemo"
    compileSdk = 36

    defaultConfig {
        applicationId = "io.github.joniexu.jsbridgedemo"
        minSdk = 24
        targetSdk = 36
        versionCode = 2
        versionName = "1.0.1"
    }

    buildTypes {
        debug {
            isDebuggable = true
        }
        release {
            isMinifyEnabled = false
        }
    }

    buildFeatures {
        // AGP 8 起 buildConfig 默认关闭；DEBUG 判定（白名单联调扩展）需要显式开启
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    kotlinOptions {
        jvmTarget = "11"
    }
}

dependencies {
    // UI 层：AndroidX Material（JSD-003：BottomSheet / Toolbar / FAB / Switch；桥能力层仍全为 framework API）
    implementation("com.google.android.material:material:1.14.0")
    // testImplementation 仅测试期使用，不进 APK
    testImplementation("junit:junit:4.13.2")
    // JVM 单测需要真实 org.json 实现（android.jar 中的 org.json 为 stub，直接调用会抛 "not mocked"）；
    // 仅 test classpath，运行时仍使用 Android 自带 org.json（JSD-002 D-06）
    testImplementation("org.json:json:20240303")
}
