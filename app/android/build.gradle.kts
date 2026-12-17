allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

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

// AGP 9.3.1 lint bug: assembleRelease runs the lintVital tasks, and for plugin modules
// (e.g. :image_picker_android) `lintVitalAnalyzeRelease` dies with
// `NoSuchMethodError: JavaDocParser.parseDataItem`. That fails `flutter build apk --release`.
// Release builds do not need lint results, so skip every lintVital task in all modules.
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) {
            enabled = false
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
