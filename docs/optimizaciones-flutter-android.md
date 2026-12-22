# Guía de Optimizaciones para Flutter en Android

Esta guía documenta todas las optimizaciones de rendimiento, consumo de memoria, tiempos de compilación, tamaño de binarios y buenas prácticas aplicadas en el proyecto.

---

## 1. Rendimiento y Memoria de Gradle (`android/gradle.properties`)

La configuración del archivo [gradle.properties](file:///home/moy45/proyectos_flutter/zylix/android/gradle.properties) influye directamente en la velocidad del ciclo de desarrollo y en la estabilidad del sistema (evitando congelamientos por saturación de RAM).

```properties
# 1. Control de Memoria JVM para Gradle
org.gradle.jvmargs=-Xmx3072M -XX:MaxMetaspaceSize=1024M -XX:ReservedCodeCacheSize=512m -XX:+HeapDumpOnOutOfMemoryError

# 2. Aceleración de Compilación y Caché
org.gradle.parallel=true
org.gradle.caching=true
org.gradle.daemon=true
org.gradle.vfs.watch=true
kotlin.daemon.jvmargs=-Xmx1536M

# 3. Optimizaciones de Android y R8
android.useAndroidX=true
android.enableJetifier=true
android.nonTransitiveRClass=true
android.enableR8.fullMode=true

# 4. Compatibilidad de Migración Flutter
android.builtInKotlin=false
android.newDsl=false
```

### Detalle de cada parámetro:

| Parámetro | Valor Configurado | Beneficio |
| :--- | :--- | :--- |
| **`org.gradle.jvmargs`** | `-Xmx3072M -XX:MaxMetaspaceSize=1024M` | Reduce el consumo desmedido de memoria de la JVM de 8–12 GB a 3 GB de Heap y 1 GB de Metaspace, evitando que la máquina se congele por falta de RAM. |
| **`org.gradle.parallel`** | `true` | Permite a Gradle compilar proyectos y tareas independientes de forma simultánea aprovechando los múltiples núcleos de la CPU. |
| **`org.gradle.caching`** | `true` | Reutiliza salidas de compilaciones anteriores en lugar de recalcular tareas que no han sufrido cambios en su código fuente. |
| **`org.gradle.daemon`** | `true` | Mantiene caliente el proceso daemon de Gradle en segundo plano, acelerando las ejecuciones consecutivas de `flutter run` y `flutter build`. |
| **`org.gradle.vfs.watch`** | `true` | Monitorea cambios en el sistema de archivos en tiempo real para evitar reescanear todo el árbol de directorios en cada build. |
| **`kotlin.daemon.jvmargs`** | `-Xmx1536M` | Limita el consumo de memoria del daemon de compilación de Kotlin a un máximo de 1.5 GB. |
| **`android.nonTransitiveRClass`** | `true` | Evita la duplicación y propagación transitiva de clases de recursos (`R.java`), acelerando builds incrementales y reduciendo el tamaño del bytecode DEX. |
| **`android.enableR8.fullMode`** | `true` | Habilita el modo agresivo del optimizador R8, aplicando análisis profundo de código muerto (*dead-code elimination*) y optimizaciones avanzadas de llamadas (*inlining*). |

---

## 2. Optimización de Descargas de Gradle Wrapper (`android/gradle/wrapper/gradle-wrapper.properties`)

```properties
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
distributionUrl=https\://services.gradle.org/distributions/gradle-8.14-bin.zip
```

* **Distribución `-bin.zip` vs `-all.zip`**: 
  * `-all.zip` incluye documentación offline, código fuente completo de Gradle y ejemplos (~180 MB).
  * `-bin.zip` contiene únicamente los binarios requeridos para compilar (~50 MB).
  * **Beneficio**: Ahorro de más de 130 MB de descarga y menor tiempo de inicialización en entornos locales y pipelines CI/CD.
  * **Versión Gradle 8.14+**: Resuelve avisos de Gradle desactualizado en versiones recientes de Flutter.

---

## 3. Compatibilidad de Java 17 y Modernización del Toolchain (`android/app/build.gradle.kts`)

```kotlin
android {
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }
}
```

* **Eliminación de Warnings Obsoletos**: Elimina avisos como `warning: [options] source value is obsolete`.
* **Soporte AGP 8.x+**: Alinea el proyecto con los estándares oficiales de Android Gradle Plugin 8.x que requieren JDK 17+.

---

## 4. Minificación, Reducción de Recursos y Exclusión de Tablas Pesadas (`android/app/build.gradle.kts`)

```kotlin
android {
    buildTypes {
        getByName("release") {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    packaging {
        resources {
            excludes += "org/bouncycastle/pqc/**"
            excludes += "META-INF/DEPENDENCIES"
            excludes += "META-INF/LICENSE*"
            excludes += "META-INF/NOTICE*"
            excludes += "META-INF/*.kotlin_module"
        }
    }
}
```

* **`isMinifyEnabled = true`**: Ofusca y remueve código no utilizado en el proyecto y librerías mediante R8.
* **`isShrinkResources = true`**: Remueve recursos gráficos, strings y XMLs no referenciados, reduciendo drásticamente el peso final del APK.
* **`packaging.resources.excludes`**: Excluye más de ~8 MB de tablas criptográficas post-cuánticas de BouncyCastle (`pqc/**`) y metadatos innecesarios de licencias arrastrados por PDFBox / iText.
* **Remoción de `play:core:1.10.3`**: Eliminación de la dependencia obsoleta monolítica de Google Play Core que ya no era requerida.

---

## 5. Gestión Eficiente de Dependencias Nativas y ML Kit (`android/app/src/main/AndroidManifest.xml`)

Dentro de la etiqueta `<application>`:

```xml
<application ...>
    <!-- Activar aceleración gráfica moderna de Impeller -->
    <meta-data
        android:name="io.flutter.embedding.android.EnableImpeller"
        android:value="true" />

    <!-- Descarga dinámica de modelos ML Kit desde Google Play Services -->
    <meta-data
        android:name="com.google.mlkit.vision.DEPENDENCIES"
        android:value="ocr,ica" />
    ...
</application>
```

* **Descarga Dinámica de Modelos**: Permite que las librerías de ML Kit descarguen los modelos entrenados a través de Google Play Services bajo demanda, en lugar de empaquetar decenas de megabytes de pesos de modelos estáticos dentro del instalador.

---

## 6. Optimización de Red y Timeouts con Dio (`lib/config/api.dart`)

```dart
class Api {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
    ),
  );
  ...
}
```

* **Reutilización de Sockets TCP**: Una única instancia estática de Dio reutiliza conexiones HTTP en lugar de instanciar clientes nuevos por petición.
* **Control de Timeouts**: Previene que peticiones colgadas por mala cobertura de red consuman batería y sockets en segundo plano.

---

## 7. Limpieza Automática de APKs Residuales en Segundo Plano (`lib/presentation/utils/apk_cleaner.dart`)

```dart
class ApkCleaner {
  static Future<void> cleanOldApks() async {
    final directory = await getExternalStorageDirectory();
    ... // Borra .apk descargados anteriormente
  }
}
```

* **Ahorro de Almacenamiento**: Al iniciar la aplicación en [lib/main.dart](file:///home/moy45/proyectos_flutter/zylix/lib/main.dart), se ejecuta de manera asíncrona sin bloquear el renderizado de la interfaz, eliminando cualquier archivo `.apk` descargado por actualizaciones previas (ahorrando ~83 MB por versión).

---

## 7. Buenas Prácticas de Rendimiento en UI y Gestión de Memoria

### A. Decodificación Inteligente de Imágenes en Memoria
Al previsualizar imágenes en Flutter (ej. fotos de alta resolución tomadas con la cámara o seleccionadas de la galería), siempre limitar el tamaño de renderizado en memoria:
```dart
Image.file(
  file,
  cacheWidth: 800, // Ajusta al ancho de pantalla necesario
)
```
*Evita que una imagen 4K ocupe 48 MB de RAM al renderizarse.*

### B. Aislamiento de Animaciones con `RepaintBoundary`
En widgets con animaciones continuas (como loaders o indicadores de progreso):
```dart
const RepaintBoundary(
  child: CircularProgressIndicator(),
)
```
*Evita que la GPU repinte el resto de la pantalla en cada frame.*

---

## 8. Estrategias de Compilación para Producción

### A. Compilación Release con Ofuscación y Debug Symbols Separados (Recomendado)
```bash
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
```
* **`--obfuscate`**: Oculta nombres de clases y funciones en Dart para mayor seguridad.
* **`--split-debug-info`**: Extrae las tablas de símbolos de depuración fuera del APK y las almacena localmente, reduciendo el tamaño del binario y permitiendo deserializar trazas de error en producción con `flutter symbolize`.

### B. Distribución en Tiendas (Google Play Store)
Para publicar en Google Play Store se debe usar siempre Android App Bundle:
```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols
```
Google Play genera automáticamente APKs optimizados para la densidad de pantalla, idioma y arquitectura de CPU de cada usuario.

### C. Generación de APKs Separados por Arquitectura (Opcional para distribución directa)
Si en el futuro se distribuye el APK fuera de Google Play Store y se desea reducir el peso:
```bash
flutter build apk --split-per-abi
```
Genera un APK por cada arquitectura (`arm64-v8a`, `armeabi-v7a`, `x86_64`), reduciendo el tamaño promedio de ~50 MB a ~15–20 MB por archivo.
