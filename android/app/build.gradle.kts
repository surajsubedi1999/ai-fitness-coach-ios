import java.util.UUID

plugins {
    id("com.android.application") version "8.10.1"
    id("org.jetbrains.kotlin.android") version "2.0.21"
    id("org.jetbrains.kotlin.plugin.compose") version "2.0.21"
    id("org.jetbrains.kotlin.plugin.serialization") version "2.0.21"
}
// macOS can sync Desktop/Documents and create invalid numbered copies in generated res/.
// Keep Studio and CLI builds in the same per-checkout local directory on those paths.
val home = File(System.getProperty("user.home"))
if (System.getProperty("os.name").startsWith("Mac") &&
    listOf("Desktop", "Documents", "Library/Mobile Documents").any { rootDir.startsWith(home.resolve(it)) }) {
    val checkout = UUID.nameUUIDFromBytes(rootDir.absolutePath.toByteArray())
    layout.buildDirectory.set(home.resolve("Library/Caches/RepSprout/$checkout/app"))
}
kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}
android {
    namespace = "com.surajsubedi.repsprout"
    compileSdk = 36
    buildFeatures.buildConfig = true
    val api = providers.gradleProperty("FITNESS_API_BASE_URL").orElse(providers.environmentVariable("FITNESS_API_BASE_URL")).orElse("").get()
    require(api.isEmpty() || api.matches(Regex("https://[A-Za-z0-9.-]+(:[0-9]+)?/api/")))
    defaultConfig {
        applicationId = "com.surajsubedi.repsprout"
        minSdk = 26
        targetSdk = 36
        versionCode = 3
        versionName = "1.0"
        for (key in listOf("FITNESS_PRIVACY_URL", "FITNESS_SUPPORT_URL")) {
            val url = providers.gradleProperty(key).orElse(providers.environmentVariable(key)).orElse("").get()
            require(url.isEmpty() || url.matches(Regex("https://[A-Za-z0-9.-]+(:[0-9]+)?(/[A-Za-z0-9._~%/-]*)?"))) { "Invalid $key" }
            buildConfigField("String", key, "\"$url\"")
        }
        buildConfigField("String", "API", "\"$api\"")
    }
    val uploadStore = providers.environmentVariable("REPSPROUT_UPLOAD_STORE").orNull
    if (!uploadStore.isNullOrBlank()) {
        val upload = signingConfigs.create("upload") {
            storeFile = file(uploadStore)
            storePassword = providers.environmentVariable("REPSPROUT_STORE_PASSWORD").get()
            keyAlias = providers.environmentVariable("REPSPROUT_KEY_ALIAS").get()
            keyPassword = providers.environmentVariable("REPSPROUT_KEY_PASSWORD").get()
        }
        buildTypes.getByName("release").signingConfig = upload
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures { compose = true }
    testOptions { unitTests.isIncludeAndroidResources = true }
}
dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.security:security-crypto:1.1.0")
    implementation("androidx.health.connect:connect-client:1.1.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    testImplementation("org.json:json:20240303")
    // Exercise the production client version rather than the test fixture's pinned beta.
    testImplementation("androidx.health.connect:connect-testing:1.0.0-alpha03") { isTransitive = false }
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
    testImplementation("androidx.compose.ui:ui-test-junit4:1.7.6")
}
