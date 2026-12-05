allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Beberapa plugin native (mis. agora_rtc_engine) memakai compileSdk lama.
// Samakan dengan compileSdk aplikasi agar dependency AndroidX modern bisa dipakai.
extra["compileSdkVersion"] = 36

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
