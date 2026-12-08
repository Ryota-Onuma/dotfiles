// Detection fixture. There is no Gradle wrapper, so verify-kotlin.sh skips every step.
plugins {
    id("org.jlleitschuh.gradle.ktlint")
    id("io.gitlab.arturbosch.detekt")
}

dependencies {
    testImplementation("io.kotest:kotest-property")
    testImplementation("com.lemonappdev:konsist")
}
