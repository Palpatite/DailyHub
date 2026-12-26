allprojects {
    repositories {
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
        google()
        mavenCentral()
    }
    configurations.all {
        resolutionStrategy {
            force("androidx.glance:glance-appwidget:1.1.1")
            force("androidx.glance:glance-material3:1.1.1")
        }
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
                        .getMethod("setCompileSdk", Integer::class.java)
                        .invoke(ext, 36)
                } catch (_: Exception) {
                    try {
                        ext.javaClass
                            .getMethod("compileSdkVersion", Int::class.javaPrimitiveType)
                            .invoke(ext, 36)
                    } catch (_: Exception) {}
                }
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
                    val comp = ext.javaClass.getMethod("getCompileOptions").invoke(ext)
                    comp.javaClass
                        .getMethod("setSourceCompatibility", JavaVersion::class.java)
                        .invoke(comp, JavaVersion.VERSION_17)
                    comp.javaClass
                        .getMethod("setTargetCompatibility", JavaVersion::class.java)
                        .invoke(comp, JavaVersion.VERSION_17)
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
            tasks.withType<JavaCompile>().configureEach {
                sourceCompatibility = "17"
                targetCompatibility = "17"
            }
            tasks.configureEach {
                if (javaClass.name.contains("KotlinCompile")) {
                    try {
                        val opts = javaClass.getMethod("getCompilerOptions").invoke(this)
                        val jvmTargetProp = opts.javaClass.getMethod("getJvmTarget").invoke(opts)
                        val jvmTargetEnum = Class.forName("org.jetbrains.kotlin.gradle.dsl.JvmTarget")
                        val jvm17 = jvmTargetEnum.getField("JVM_17").get(null)
                        jvmTargetProp.javaClass
                            .getMethod("set", Object::class.java)
                            .invoke(jvmTargetProp, jvm17)
                    } catch (_: Exception) {}
                }
            }
        }
    }
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
