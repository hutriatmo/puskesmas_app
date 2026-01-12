pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            val lp = file("local.properties")
            if (lp.exists()) {
                lp.inputStream().use { properties.load(it) }
                val p = properties.getProperty("flutter.sdk")
                if (p != null) return@run p
            }
            // Fallback to environment variable FLUTTER_ROOT if local.properties is missing
            val envFlutter = System.getenv("FLUTTER_ROOT")
            if (!envFlutter.isNullOrEmpty()) return@run envFlutter
            throw IllegalStateException("flutter.sdk not set in local.properties and FLUTTER_ROOT is not set. Run 'flutter' once or set FLUTTER_ROOT environment variable.")
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.9.1" apply false
    // START: FlutterFire Configuration
    id("com.google.gms.google-services") version("4.3.15") apply false
    // END: FlutterFire Configuration
    id("org.jetbrains.kotlin.android") version "2.1.0" apply false
}

include(":app")
