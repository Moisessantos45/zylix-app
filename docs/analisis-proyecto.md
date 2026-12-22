# Análisis del Proyecto Zylix

**Versión:** 1.9.8+20  
**Plataforma:** Android (API 23+)  
**Stack:** Flutter 3.x / Dart 3.x + Kotlin nativo

---

## 1. Descripción General

Zylix es una aplicación móvil Android que ofrece **15 herramientas offline** para manipulación de PDFs e imágenes. Sigue una arquitectura de **Thin Client con Native Backend**: la capa Dart/Flutter solo maneja la UI y delega todo el procesamiento pesado a código Kotlin nativo vía `MethodChannel`.

---

## 2. Estructura del Proyecto

```
zylix/
├── lib/                              # Código Dart/Flutter (42 archivos)
│   ├── main.dart                     # Entry point
│   ├── config/
│   │   ├── api.dart                  # Cliente HTTP (Dio) para versión checking
│   │   ├── config.dart               # Variables de entorno compilación
│   │   ├── service/
│   │   │   ├── native_bridge.dart    # Bridge MethodChannel (410 líneas, ~25 métodos)
│   │   │   └── custom_content_image_provider.dart
│   │   └── utils/
│   │       ├── custom_navigator.dart # Navegación con fade transitions
│   │       └── snackbar_helper.dart
│   ├── domain/                       # VACÍO - sin lógica de negocio en Dart
│   └── presentation/
│       ├── screens/                  # 16 pantallas
│       ├── shared/                   # Colores, mixins
│       ├── utils/                    # UriImage provider
│       └── widgets/                  # Atomic Design
│           ├── atoms/                # 3 componentes base
│           ├── molecules/            # 8 componentes compuestos
│           └── organisms/            # 4 componentes complejos
├── android/
│   └── app/src/main/kotlin/com/example/zylix/
│       ├── MainActivity.kt          # 804 líneas - centro del bridge
│       ├── PdfProcessor.kt          # Merge, split, optimize, img-to-pdf, pdf-to-img
│       ├── ImageProcessor.kt        # Optimize, convert format, thumbnails
│       ├── ImageBgRemoverProcessor.kt # ML Kit Selfie Segmentation
│       ├── PdfRotateProcessor.kt    # Rotación de páginas
│       ├── PdfWatermarkProcessor.kt # Marcas de agua
│       ├── PdfTextExtractorProcessor.kt # Extracción de texto
│       ├── FileUtils.kt             # Helpers de I/O
│       ├── UriHelper.kt             # URI-to-bytes, filename extraction
│       ├── AppVersionManager.kt     # Tracking de versiones
│       └── Notification.kt          # Notificaciones locales
├── assets/
├── test/
├── pubspec.yaml
└── README.md
```

---

## 3. Arquitectura

### 3.1 Patrón General

```
┌──────────────────────────────────────────────────┐
│                   Flutter/Dart                    │
│                                                   │
│  Screens (StatefulWidgets)                        │
│       │                                           │
│       ▼                                           │
│  NativeBridge (static methods)                    │
│       │                                           │
│       ▼ MethodChannel "com.example.zylix/channel"  │
├──────────────────────────────────────────────────┤
│                   Kotlin/Android                  │
│                                                   │
│  MainActivity.kt (MethodCallHandler)              │
│       │                                           │
│       ▼ when(method) { ... }                      │
│       ├── File I/O (pick, copy, cache)            │
│       ├── PDF Processing (iTextG + PDFBox)        │
│       ├── Image Processing (BitmapFactory)        │
│       ├── ML Kit (Scanner + Selfie Segmentation)  │
│       └── System (notifications, APK install)     │
└──────────────────────────────────────────────────┘
```

### 3.2 Características Arquitectónicas

| Aspecto | Decisión |
|---|---|
| State Management | Ninguno. `StatefulWidget` con `ValueNotifier` local |
| Navegación | Imperativa con `Navigator.push` + fade transitions custom |
| Router | No usa ningún paquete de routing |
| DI / Inyección | No tiene. Clases estáticas (`NativeBridge`, `Api`, `Config`) |
| Capa de dominio | Vacía - sin entidades, repositorios o casos de uso en Dart |
| Procesamiento pesado | Kotlin Coroutines en `Dispatchers.IO` (no bloquea UI thread) |
| Comunicación | `MethodChannel` - canal único con ~25 métodos |

---

## 4. Inventario de Herramientas

### 4.1 Herramientas PDF (8)

| Herramienta | Screen Dart | Procesador Nativo |
|---|---|---|
| Comprimir PDF | `optimize_pdf.dart` | `PdfProcessor.optimizePdfs` |
| Unir PDFs | `merge_pdf.dart` | `PdfProcessor.mergePdfs` |
| Separar PDF | `split_pdf.dart` | `PdfProcessor.splitPdfs` |
| PDF a Imágenes | `pdf_to_img.dart` | `PdfProcessor.pdfsToImages` |
| Imágenes a PDF | `img_to_pdf.dart` | `PdfProcessor.imgToPdf` |
| Extraer Texto | `extract_text_pdf.dart` | `PdfTextExtractorProcessor` |
| Marca de Agua | `watermark_pdf_screen.dart` | `PdfWatermarkProcessor` |
| Rotar Páginas | `rotate_pdf_screen.dart` | `PdfRotateProcessor` |

### 4.2 Herramientas de Imagen (5)

| Herramienta | Screen Dart | Procesador Nativo |
|---|---|---|
| Comprimir Imagen | `optimize_img.dart` | `ImageProcessor.optimizeImages` |
| Conversión Formatos | `img_to_format.dart` | `ImageProcessor.convertImagesToFormat` |
| Quitar Fondo | `remove_bg_img.dart` | `ImageBgRemoverProcessor` |
| Recortar & Rotar | `crop_rotate_image_screen.dart` | `image_cropper` (Flutter plugin) |
| Escáner Documentos | `document_scanner_screen.dart` | ML Kit GmsDocumentScanning |

### 4.3 Otras Pantallas

| Pantalla | Propósito |
|---|---|
| `welcome.dart` | Onboarding / primera vez |
| `home.dart` | Dashboard con grilla de herramientas |
| `about.dart` | Info de la app y descarga de actualizaciones |

---

## 5. NativeBridge (`lib/config/service/native_bridge.dart`)

Clase estática que expone ~25 métodos como `Future`s. Cada método invoca el `MethodChannel` y maneja errores con try/catch. Después de operaciones de procesamiento, siempre llama a `clearCache()` en un bloque `finally`.

### Métodos expuestos

**File I/O:**
- `getBytesFromUri(uri)` → `Uint8List`
- `pickMultipleImages()` → `List<String>` (URIs)
- `pickMultiplePDFs()` → `List<String>` (URIs)
- `pickFolder()` → `String?`
- `copyUriToDirectory(sourceUri, outputDirPath, fileName)`
- `getFileNamesBatch(listPaths)` → `List<String>`
- `setExecutable(path)` → `bool`

**PDF Processing:**
- `imgToPdf(imagePaths, pdfName, outputPdfPath)`
- `pdfToImg(pdfPaths, outputImagePath)`
- `mergePdfs(pdfPaths, pdfName, outputPdfPath)`
- `splitPdf(pdfPaths, outputDirPath, startPage, endPage, splitAt)`
- `optimizePdf(pdfPath, quality, directoryPath)`
- `extractTextFromPdfs(pdfPaths, outputDirPath)`
- `rotatePdfs(pdfPaths, outputDirPath, {angle, pageRange})`
- `addWatermarkToPdfs(pdfPaths, outputDirPath, {watermarkText, opacity, fontSize})`

**Image Processing:**
- `optimizeImage(imagePath, quality, outputImagePath)`
- `convertImgFormat(imagePaths, format, outputImagePath)`
- `removeImageBackground(imagePaths, outputDirPath)`
- `scanDocument()` → `Map<String, dynamic>?`

**System:**
- `getAppVersion()` → `Map<String, dynamic>?`
- `installApk(filePath)`
- `restartApp()`
- `clearCache()`
- `saveKeyValue(key, bool)` / `getKeyValue(key)` → `bool`
- `saveKeyValueInt(key, int)` / `getKeyValueInt(key)` → `int`
- `showNotification(title, message, channelId)`

---

## 6. Código Nativo (Kotlin)

### 6.1 MainActivity.kt (804 líneas)

Implementa `MethodChannel.SetMethodCallHandler` y maneja todos los métodos en un `when` gigante. Puntos clave:

- **File picking**: Usa `startActivityForResult` con `Intent.ACTION_GET_CONTENT` para imágenes y PDFs, e `Intent.ACTION_OPEN_DOCUMENT_TREE` para carpetas.
- **Document Scanner**: Usa `GmsDocumentScanning.getClient()` de ML Kit, con `startIntentSenderForResult`.
- **Procesamiento asíncrono**: Cada operación pesada lanza una corutina en `Dispatchers.IO` y postea el resultado en `Dispatchers.Main`.
- **Cache management**: Limpia `cacheDir` y `externalCacheDir` al destruir la Activity y después de cada operación.

### 6.2 PdfProcessor.kt

Procesador principal de PDFs usando **iTextG 5.5.10** y **PDFBox Android**.

| Método | Librería | Descripción |
|---|---|---|
| `imgToPdf` | `android.graphics.pdf.PdfDocument` | Crea PDF desde bitmaps escalados |
| `pdfsToImages` | `PdfRenderer` (API 21+) | Renderiza cada página a PNG |
| `mergePdfs` | `PDFMergerUtility` (PDFBox) | Combina múltiples PDFs |
| `splitPdfs` | `Splitter` (PDFBox) | Divide por rangos de páginas |
| `optimizePdfs` | iTextG | Reduce tamaño re-comprimiendo |

### 6.3 ImageProcessor.kt

Procesamiento de imágenes usando `BitmapFactory` y `Bitmap.CompressFormat`.

| Método | Descripción |
|---|---|
| `optimizeImages` | Redimensiona y re-comprime (calidad configurable) |
| `convertImagesToFormat` | Convierte entre JPG, PNG, WEBP_LOSSY, WEBP_LOSSLESS, BMP, TIFF |
| `loadBitmapFromPath` | Carga bitmap desde URI content o File |
| `sortedByName` | Ordena archivos numérica/alfabéticamente (usado por PDF e Image processors) |
| `calculateInSampleSize` | Calcula subsampling para thumbnails |

### 6.4 ImageBgRemoverProcessor.kt

Usa **ML Kit Selfie Segmentation** para detectar personas y crear un PNG con fondo transparente.

### 6.5 PdfRotateProcessor.kt

Rota páginas de PDF usando iTextG. Soporta ángulos de 90, 180, 270 grados y rangos de páginas específicos (ej: "1,3-5").

### 6.6 PdfWatermarkProcessor.kt

Añade texto diagonal semitransparente a todas las páginas del PDF usando iTextG. Parámetros: texto, opacidad (10-90%), tamaño de fuente.

### 6.7 PdfTextExtractorProcessor.kt

Extrae texto de PDFs digitales usando iTextG. Guarda resultado como `.txt`.

### 6.8 FileUtils.kt

Helpers para:
- `createOutputFile`: Crea archivos en rutas normales o `content://` URIs
- `createSubfolder`: Crea subcarpetas para organización
- `createSubfolderDocumentFile`: Versión SAF para content URIs
- `setExecutable`: Permisos de ejecución

---

## 7. Flujo de Datos Típico

```
1. Usuario toca herramienta en HomeScreen
2. CustomNavigator.pushFade → pantalla de herramienta
3. Usuario selecciona archivos (NativeBridge.pickMultipleImages/PDFs)
4. Usuario configura opciones (calidad, formato, etc.)
5. Usuario selecciona carpeta de salida (NativeBridge.pickFolder)
6. Usuario presiona "Procesar"
7. NativeBridge llama al método correspondiente vía MethodChannel
8. MainActivity recibe el call, lanza corutina en Dispatchers.IO
9. Procesador nativo (Kotlin) ejecuta la operación
10. Resultado se postea de vuelta a Main thread
11. Flutter recibe la respuesta y muestra SnackBar de éxito/error
12. NativeBridge.clearCache() se ejecuta en finally
```

---

## 8. Dependencias

### Flutter/Dart (`pubspec.yaml`)

| Paquete | Versión | Uso |
|---|---|---|
| `flutter` | SDK | Framework UI |
| `dio` | ^5.9.0 | HTTP para version checking |
| `path_provider` | ^2.1.5 | Rutas de sistema |
| `image_cropper` | ^12.2.1 | Recorte y rotación de imágenes (UCrop) |
| `cupertino_icons` | ^1.0.8 | Iconos iOS |
| `flutter_lints` | ^6.0.0 | Linting (dev) |

### Android/Kotlin

| Librería | Uso |
|---|---|
| iTextG 5.5.10 | Manipulación PDF (merge, split, compress, watermark, rotate, text extract) |
| PDFBox Android (TomRoush) | Renderizado PDF a imágenes |
| ML Kit Document Scanner | Escaneo de documentos con cámara |
| ML Kit Selfie Segmentation | Eliminación de fondo en imágenes |
| Kotlin Coroutines | Procesamiento asíncrono |
| ProcessPhoenix | Reinicio de app |
| AndroidX DocumentFile | Acceso a SAF (Storage Access Framework) |

---

## 9. Estado Actual y Deuda Técnica

### Fortalezas
- ✅ Procesamiento 100% offline
- ✅ UI fluida (procesamiento en background threads)
- ✅ Ordenamiento inteligente de archivos en operaciones batch
- ✅ Atomic Design para organización de widgets
- ✅ Cobertura completa de herramientas PDF e imagen

### Deuda Técnica
- ⚠️ `domain/` vacío — no hay separación de lógica de negocio
- ⚠️ Sin state management — escalabilidad limitada
- ⚠️ `MainActivity.kt` con 804 líneas (God Object)
- ⚠️ `startActivityForResult` deprecated (no usa Activity Result API)
- ⚠️ Sin testing automatizado del lado nativo
- ⚠️ Sin manejo de errores robusto en la capa Dart (mayoría son try/catch genéricos)

---

## 10. Pantallas (Flujo de Navegación)

```
WelcomeScreen (primera vez)
    │
    ▼
HomeScreen (dashboard)
    │
    ├── AboutScreen
    ├── MergePdfScreen
    ├── SplitPdfScreen
    ├── OptimizePdfScreen
    ├── PdfToImageScreen
    ├── ExtractTextPdfScreen
    ├── WatermarkPdfScreen
    ├── RotatePdfScreen
    ├── ImageToPdfScreen
    ├── OptimizeImageScreen
    ├── ImageToFormatConverterScreen
    ├── RemoveBgImageScreen
    ├── CropRotateImageScreen
    └── DocumentScannerScreen
```
