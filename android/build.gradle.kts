allprojects {
    repositories {
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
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
    if (name != "app") {
        afterEvaluate {
            extensions.findByName("android")?.let { ext ->
                try {
                    ext.javaClass
                        .getMethod("setNdkVersion", String::class.java)
                        .invoke(ext, "30.0.14904198")
                } catch (_: Exception) {}
                try {
                    ext.javaClass
                        .getMethod("setBuildToolsVersion", String::class.java)
                        .invoke(ext, "36.1.0")
                } catch (_: Exception) {}
                try {
                    val enb = ext.javaClass.getMethod("getExternalNativeBuild").invoke(ext)
                    val cmake = enb.javaClass.getMethod("getCmake").invoke(enb)
                    if (cmake.javaClass.getMethod("getPath").invoke(cmake) != null) {
                        cmake.javaClass
                            .getMethod("setVersion", String::class.java)
                            .invoke(cmake, "4.1.2")
                    }
                } catch (_: Exception) {}
            }
        }
    }
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
