import java.security.MessageDigest

plugins {
    id("com.android.application")
}
android {
    namespace = "com.mohanpednekar.puzzall"
    compileSdk = 35
    buildFeatures { buildConfig = true }

    defaultConfig {
        applicationId = "com.mohanpednekar.puzzall"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
        buildConfigField("boolean", "INTERNAL_PUZZLE_PREVIEWS", "false")
    }
}

val enginePin = "4e5ae011275da2b02eecf4e22c4875e299e4bfde"
val prepared = layout.buildDirectory.dir("puzzlecore")
android {
    defaultConfig {
        ndk { abiFilters += setOf("arm64-v8a", "x86_64") }
    }
    sourceSets.getByName("main") {
        java.srcDir(prepared.map { it.dir("java") })
        jniLibs.srcDir(prepared.map { it.dir("jniLibs") })
    }
    packaging {
        jniLibs { useLegacyPackaging = false }
    }
    buildTypes.getByName("debug") { buildConfigField("boolean", "INTERNAL_PUZZLE_PREVIEWS", "true") }
    // The isolated CI package proof must not create a debug signing key or
    // download AGP's older default NDK. Ordinary builds keep all defaults;
    // only the dedicated unsigned debug invocation uses the installed r30.
    if (providers.gradleProperty("unsignedConsumerProof").orNull == "true") {
        check(gradle.startParameter.taskNames == listOf(":app:assembleDebug")) {
            "Unsigned consumer proof permits only the dedicated :app:assembleDebug invocation"
        }
        ndkVersion = "30.0.16248370"
        buildTypes.getByName("debug").signingConfig = null
    }
}

val verifyPuzzleCore by tasks.registering {
    doLast {
        val root = prepared.get().asFile
        check(root.resolve("revision.txt").isFile &&
            root.resolve("revision.txt").readText().trim() == enginePin) {
            "Prepare the pinned native engine with android/tools/prepare-engine.sh"
        }
        val manifest = root.resolve("sha256.txt")
        check(manifest.isFile) { "Missing audited native closure manifest" }
        val expected = mutableSetOf<String>()
        manifest.readLines().filter { it.isNotBlank() }.forEach { line ->
            val parts = line.split("  ", limit = 2)
            check(parts.size == 2 && parts[0].matches(Regex("[0-9a-f]{64}")))
            val path = parts[1]
            check(path.matches(Regex("(java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative\\.java|jniLibs/(arm64-v8a|x86_64)/lib[A-Za-z0-9_.+-]+\\.so)")))
            check(expected.add(path))
            val file = root.resolve(path)
            check(file.isFile)
            val digest = MessageDigest.getInstance("SHA-256")
            file.inputStream().use { input ->
                val buffer = ByteArray(65536)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    if (count > 0) digest.update(buffer, 0, count)
                }
            }
            check(digest.digest().joinToString("") { "%02x".format(it) } == parts[0]) {
                "Prepared engine hash changed: $path"
            }
        }
        check(expected.contains("java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java"))
        for (abi in listOf("arm64-v8a", "x86_64")) {
            check(expected.contains("jniLibs/$abi/libPuzzleMechanicsC.so"))
            check(expected.contains("jniLibs/$abi/libpuzzle_mechanics_jni.so"))
        }
        val actual = listOf("java", "jniLibs").flatMap { dir ->
            root.resolve(dir).walkTopDown().filter { it.isFile }.map { it.relativeTo(root).invariantSeparatorsPath }.toList()
        }.toSet()
        check(actual == expected) { "Unexpected or missing native payload files" }
    }
}
tasks.named("preBuild") { dependsOn(verifyPuzzleCore) }
