<p align="center">
  <img src="./assets/logo.png" alt="OneStepConverter Logo" width="160" height="160">
</p>

<h1 align="center">OneStepConverter</h1>

<p align="center">
  <strong>Conversor y compresor de lotes de video nativo para macOS en un solo paso</strong><br>
  <em>By Patrick Jhonatan Hernandez</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Version-1.0.0-864AF9?style=flat-square" alt="Version 1.0.0">
  <img src="https://img.shields.io/badge/Platform-macOS%2014.0%2B-blue?style=flat-square&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6.0-orange?style=flat-square&logo=swift" alt="Swift 6">
  <img src="https://img.shields.io/badge/Architecture-Apple%20Silicon-purple?style=flat-square&logo=apple" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Built%20with-OpenSpec-864AF9?style=flat-square" alt="Built with OpenSpec">
  <img src="https://img.shields.io/badge/License-Open%20Source-green?style=flat-square" alt="Open Source">
</p>

---

## 🎯 ¿Qué es OneStepConverter?

**OneStepConverter** es una aplicación de escritorio nativa para macOS diseñada para simplificar y automatizar en un solo paso el procesamiento, normalización y compresión de lotes de video.

### El problema que resuelve
Anteriormente, normalizar y comprimir lotes de video requería un flujo engorroso con hasta tres herramientas distintas:
1. **Smart Converter:** Para convertir formatos incompatibles (`.avi`, `.mkv`, `.ts`, etc.) a formato universal `.mp4` (H.264 + AAC).
2. **Video Compressor:** Para reducir drásticamente el peso de los archivos, lo cual generaba contenedores intermedios `.mov`.
3. **Atajos / FFmpeg CLI:** Un script de terminal (`ffmpeg -i input.mov -c copy output.mp4`) para re-empaquetar los `.mov` de vuelta a `.mp4` universal sin recomprimir.

### La solución en un solo paso
**OneStepConverter** reemplaza todo ese flujo en una sola pasada directa:
- **Inspección automática (`ffprobe`):** Analiza códecs, resoluciones, bitrate y duración exacta en microsegundos.
- **Ingesta Múltiple sin Límite de Videos:** Soporta arrastrar y soltar (Drag & Drop) o seleccionar simultáneamente **múltiples carpetas completas y/o múltiples videos** con escaneo recursivo inteligente, permitiendo seguir agregando archivos antes de iniciar el procesamiento.
- **Detección de Videos en Papelera y Modal 4K+:** Valida al agregar videos y antes de procesar qué archivos ya existen en la Papelera de macOS (local y volúmenes externos) para elegir si omitirlos o reprocesarlos, y consulta individualmente si reducir videos 4K+ a 1080p.
- **Agrupación por Carpetas y Modo Privado:** En la vista **PROCESANDO** y modales, los videos se agrupan bajo encabezados por carpeta de origen. Con el **Modo Privado** activo, tanto carpetas como videos (y popovers de error) se enmascaran automáticamente (`Carpeta 1`, `Video 1`, etc.).
- **Regla de Umbral de Compresión (< 300MB) y Protección Anti-Inflación:** Los videos menores a 300 MB no se comprimen innecesariamente; al convertir sin compresión se realiza remuxeo directo (`-c copy` / `-tag:v hvc1`) y una validación post-proceso garantiza que el archivo resultante **nunca pese más que el original**.
- **Formatos Universales:** Soporte de salida en **MP4** ("tipo Android"), **MOV** o extracción de audio en **MP3**, con decodificación por hardware (`VideoToolbox`) y `libx264` con límite de hilos de CPU (~50%).
- **Indicador en la Barra de Menús con Popover Liquid Glass:** Mientras hay un lote en proceso, muestra en la barra de menús de macOS el ícono de cámara y el contador en vivo (`31/55`) y despliega un popover nativo Liquid Glass con el avance global, tiempo restante, porcentaje y acceso directo a la ventana principal.
- **Control Total de Cola y Reanudación Resiliente (JSON):** Cancelación inmediata de `ffmpeg` con conteo exacto de cancelados, botón **Cancelar todo** y botón **Continuar después** respaldado por memoria corta en JSON (`pending_session.json`) que sobrevive a cierres normales (`Cmd+Q`) o forzados.
- **Seguridad Absoluta de Archivos y Notificaciones:** Valida integridad (`terminationStatus == 0`, tamaño > 0, duración concordante) antes de enviar el original a la **Papelera de macOS** (`FileManager.trashItem`) y muestra el ahorro total al finalizar junto con una notificación nativa.

---

## 📸 Capturas de la Aplicación

| Inicio (Dropzone Múltiple) | Confirmación y Opciones |
| :---: | :---: |
| ![Inicio](assets/InicioV2.png) | ![Confirmar Compresión](assets/ConfirmarCompresionV2.png) |

| Procesando (Agrupado por Carpeta) | Proceso Completado (Vista Unificada) |
| :---: | :---: |
| ![Procesando](assets/ConvirtiendoV2.png) | ![Conversión Completada](assets/ConversionCompletadaV2.png) |

### Indicador en la Barra de Menús (macOS)
<p align="center">
  <img src="assets/IndicadorBarraMenus.png" alt="Indicador en la barra de menús de macOS">
</p>

---

## ✨ Características Principales

- **Garantía Universal de Cero Inflación de Peso:** Al convertir sin comprimir (o para videos < 300 MB), OneStepConverter realiza remuxeo directo de streams (`-c copy` / `-tag:v hvc1`) en segundos, garantizando que el tamaño resultante sea exactamente igual o menor al original sin inflar el peso.
- **Diseño Espacial Dark Mode:** Interfaz construida en SwiftUI nativo con materiales Liquid Glass (`.ultraThinMaterial`), reflejos a -45° y resplandor neón púrpura pulsante continuo.
- **Motor Asíncrono Swift 6:** Arquitectura basada en actores de concurrencia (`actor VideoProcessor`, `@Observable QueueViewModel`) sin bloqueos en el hilo principal.
- **Límite Inteligente de Ingesta:** Protección de hasta 40 videos por lote con alerta visual en rojo neón y temporizador automático de recuperación.
- **Cancelación Granular:** Permite omitir o eliminar videos individuales de la cola sin interrumpir el procesamiento del resto del lote.

---

## 🎨 Diseño de Interfaz en Figma

El diseño visual, componentes Liquid Glass, paleta de colores Dark Mode espacial y las pantallas del proyecto están disponibles en Figma:
- 🔗 **Vistas del Proyecto en Figma:** [Ver en Figma](https://www.figma.com/riffs/df7aa8a7-1b29-4f86-9ea7-78a8774aa906)

---

## 💻 Requisitos del Sistema

- **Sistema Operativo:** macOS 14.0 Sonoma, macOS 15 Sequoia o superior.
- **Arquitectura:** Apple Silicon (M1/M2/M3/M4) e Intel (x86_64).
- **Motor Multimedia:** `ffmpeg` y `ffprobe` instalados en el sistema (rutas estándar `/opt/homebrew/bin` o `/usr/local/bin`).

### Instalación de dependencias (Homebrew)
Si aún no cuentas con FFmpeg en tu Mac, instálalo fácilmente con:
```bash
brew install ffmpeg
```

---

## 📦 Instalación

### Opción 1: Archivo `.dmg` (Recomendado)
1. Descarga la versión más reciente de `OneStepConverter.dmg` desde la sección de **Releases** en GitHub.
2. Abre el archivo `.dmg` y arrastra **OneStepConverter.app** a tu carpeta **/Applications**.
3. Abre OneStepConverter desde Spotlight o tu carpeta de Aplicaciones.
   > **Nota sobre macOS Gatekeeper:** Al ser una distribución independiente de código abierto con firma ad-hoc, si macOS muestra la advertencia *"OneStepConverter no se puede abrir porque el desarrollador no ha sido verificado"*, haz clic derecho sobre la aplicación en `/Applications` y selecciona **Abrir**, luego confirma la apertura. Solo es necesario la primera vez.

---

## 🛠️ Compilación y Empaquetado desde Código Fuente

### Prerrequisitos para desarrolladores
- macOS 14.0+ con Xcode 15 o superior instalado.
- Herramientas de línea de comandos de Xcode (`xcode-select --install`).

### Compilar en modo Debug
```bash
# Clonar el repositorio
git clone https://github.com/tu-usuario/onestepconverter.git
cd onestepconverter

# Compilar con xcodebuild
xcodebuild -project onestepconverter.xcodeproj \
  -scheme onestepconverter \
  -configuration Debug build
```

### Generar el Instalador DMG (Release)
El proyecto incluye un script automatizado para compilar en Release, aplicar firma de código ad-hoc y empaquetar el instalador `.dmg`:
```bash
./scripts/build_dmg.sh
```
El instalador resultante estará disponible en `dist/OneStepConverter.dmg`.

---

## 📁 Arquitectura del Proyecto

```text
onestepconverter/
├── assets/
│   └── logo.png                        # Logotipo oficial para documentación
├── scripts/
│   └── build_dmg.sh                    # Script de compilación y empaquetado DMG
├── specs/                              # Especificaciones de desarrollo (SDD)
├── onestepconverter/
│   ├── onestepconverterApp.swift       # Punto de entrada y configuración de ventana (760x560)
│   ├── App/
│   │   └── AppDelegate.swift           # Ciclo de vida y notificaciones (UNUserNotificationCenter)
│   ├── Core/
│   │   ├── Models/
│   │   │   ├── VideoItem.swift         # Modelo de datos, estados, progreso, ETA y regla 300MB
│   │   │   ├── ConversionProfile.swift # Perfiles de codificación (Equilibrado, Rápido, Audio)
│   │   │   └── ConversionOptions.swift # Configuración de lote (comprimir, modo privado, formato)
│   │   ├── Services/
│   │   │   ├── FFmpegLocator.swift     # Detección dinámica de ffmpeg/ffprobe en macOS
│   │   │   ├── VideoInspector.swift    # Inspección de metadatos JSON con ffprobe
│   │   │   ├── VideoProcessor.swift    # Motor de ejecución de FFmpeg y lectura de pipe:1
│   │   │   ├── FileTrashManager.swift  # Validación de salida y envío a Papelera de macOS
│   │   │   └── NotificationManager.swift # Despacho de notificaciones locales de macOS
│   │   └── ViewModels/
│   │       └── QueueViewModel.swift    # Orquestador observable del estado y la cola
│   ├── UI/
│   │   ├── Theme/
│   │   │   └── AppTheme.swift          # Gradientes, paleta de colores espaciales y estilos
│   │   ├── Components/
│   │   │   ├── GlowingOrbView.swift    # Orbe Liquid Glass reutilizable con resplandor neón
│   │   │   ├── NeonProgressBar.swift   # Barra de progreso púrpura neón
│   │   │   └── VideoRowView.swift      # Fila de video con progreso y botón individual
│   │   └── Views/
│   │       ├── MainContainerView.swift # Enrutador de estados de navegación
│   │       ├── MenuBarProgressView.swift # Indicador de barra de menús y popover Liquid Glass
│   │       ├── DropzoneView.swift      # Vista 1 e intermedia (Inicio y Confirmar Lote)
│   │       ├── ConvertingView.swift    # Vista 2 (Cola de conversión y progreso global)
│   │       └── CompletedView.swift     # Vista 3 (Resumen de métricas de reducción)
│   ├── Resources/
│   │   ├── Fonts/                      # Tipografías Inter integradas
│   │   └── Logo.png                    # Icono en alta resolución
│   └── Assets.xcassets/                # Catálogo de imágenes vectoriales y AppIcon
└── onestepconverter.xcodeproj/        # Configuración del proyecto Xcode
```

---

## 📐 Metodología: Spec-Driven Development (OpenSpec)

Este proyecto utiliza **[OpenSpec](https://openspec.dev)** para Spec-Driven Development (SDD), manteniendo las especificaciones locales y flujos de agente como guía de desarrollo:
- **`openspec/config.yaml`**: Contexto técnico del proyecto, reglas por artefacto y guías operativas en español.
- **`openspec/specs/`**: Especificaciones base por capacidad (`video-ingestion`, `video-processing`, `file-integrity-and-trash`, `queue-ui-and-navigation`, `notifications-and-distribution`) junto con el respaldo histórico de fases anteriores en `openspec/specs/_legacy-backup/`.
- **`openspec/changes/`**: Cambios aislados (propuestas, delta specs, diseño y tareas) gestionados con el CLI (`openspec list`, `openspec validate --all --strict`).
- **Skills y Workflows OPSX (`.agents/`)**: Suite completa de 12 skills y 12 comandos instalados para Antigravity (`/opsx-propose`, `/opsx-explore`, `/opsx-apply`, `/opsx-update`, `/opsx-sync`, `/opsx-archive`, `/opsx-new`, `/opsx-continue`, `/opsx-ff`, `/opsx-bulk-archive`, `/opsx-verify`, `/opsx-onboard`).
- **Control de versiones**: Los directorios locales de OpenSpec y agentes (`openspec/`, `.agents/`, `specs/`) se encuentran ignorados en `.gitignore`. Para inicializarlos en un entorno nuevo, ejecuta `openspec init --tools antigravity --language es`.

---

## 👤 Autor y Créditos

Desarrollado con dedicación por:
- **Patrick Jhonatan Hernandez** — *Arquitectura, Diseño y Desarrollo*

---

## 📄 Licencia

Este proyecto es de código abierto bajo la licencia [MIT](LICENSE).
