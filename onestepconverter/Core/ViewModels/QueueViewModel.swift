//
//  QueueViewModel.swift
//  OneStepConverter
//
//  ViewModel que gestiona la ingesta, validación, orquestación de conversión y navegación (Fase 5).
//

import SwiftUI
import UniformTypeIdentifiers

/// Estados de pantalla principales de la aplicación
enum AppScreenState: Equatable {
    case dropzone
    case converting
    case completed
}

/// Estados visuales de la Dropzone y la ingesta
enum DropzoneUIState: Equatable {
    case idle
    case draggingOver
    case importing
    case limitExceeded
    case readyToConvert
}

/// Métricas de almacenamiento del último lote procesado para mostrar en la Dropzone unificada
nonisolated struct LastBatchMetrics: Sendable {
    let completedVideosCount: Int
    let totalOriginalBytes: Int64
    let totalFinalBytes: Int64
    let totalSavedBytes: Int64
    let formattedTotalSaved: String
    let formattedTotalOriginal: String
    let formattedTotalFinal: String
    let hasStorageSavings: Bool
}

/// Entrada de video indexada dentro de una agrupación por carpeta (V2)
nonisolated struct VideoFolderEntry: Identifiable, Sendable {
    let globalIndex: Int
    let item: VideoItem
    var id: UUID { item.id }
}

/// Grupo ordenado de videos pertenecientes a una misma carpeta padre (V2)
nonisolated struct VideoFolderGroup: Identifiable, Sendable {
    let id: String
    let folderName: String
    let folderIndex: Int
    let entries: [VideoFolderEntry]

    /// Indica si todos los videos de esta carpeta aún están en espera
    var isAllQueued: Bool {
        entries.allSatisfy { $0.item.status == .queued || $0.item.status == .ready }
    }
}

/// Gestiona la cola de videos a procesar, su inspección, conversión con FFmpeg y estados de navegación.
@Observable
@MainActor
final class QueueViewModel {
    // MARK: - Propiedades de Estado
    var screenState: AppScreenState = .dropzone
    var items: [VideoItem] = []
    var uiState: DropzoneUIState = .idle
    var options: ConversionOptions = ConversionOptions()

    /// Métricas del último lote procesado (para exhibir en DropzoneView)
    var lastBatchMetrics: LastBatchMetrics? = nil

    /// Controla la visibilidad del modal de confirmación para videos 4K+
    var isShowing4KModal: Bool = false

    /// Controla la visibilidad del modal de confirmación para videos ya presentes en la Papelera
    var isShowingTrashModal: Bool = false

    /// Indica si la cola fue restaurada desde "Continuar después" y espera reanudación
    var isSessionPaused: Bool = false

    // MARK: - Propiedades Privadas del Motor
    private let processor = VideoProcessor()
    private var conversionTask: Task<Void, Never>?
    private var currentProcessingId: UUID?
    private var isPausingForLater: Bool = false
    private var isCancellingAll: Bool = false
    private var limitExceededTimerTask: Task<Void, Never>?
    private var stateBeforeExceeded: DropzoneUIState = .idle
    private var processingActivity: NSObjectProtocol?

    init() {
        restoreSavedSessionIfNeeded()
    }

    /// Extensiones de video compatibles para ingesta (.ts incluido)
    private let supportedExtensions: Set<String> = [
        "mp4", "mov", "avi", "mkv", "m4v", "webm", "flv", "wmv", "ts", "m2ts", "mts"
    ]

    // MARK: - Propiedades Computadas de Progreso Global

    /// Índice del video actualmente en conversión
    var currentProcessingIndex: Int? {
        items.firstIndex(where: { $0.status == .converting })
    }

    /// Cantidad de videos completados exitosamente
    var completedCount: Int {
        items.filter { $0.status == .completed }.count
    }

    /// Cantidad de videos cancelados en el lote actual
    var cancelledCount: Int {
        items.filter { $0.status == .cancelled }.count
    }

    /// Total de videos activos del lote (excluyendo cancelados)
    var activeTotalCount: Int {
        items.filter { $0.status != .cancelled }.count
    }

    /// Subtítulo formateado para videos cancelados (ej. "1 video cancelado", "4 videos cancelados")
    var formattedCancelledCount: String? {
        let count = cancelledCount
        guard count > 0 else { return nil }
        return count == 1 ? "1 video cancelado" : "\(count) videos cancelados"
    }

    /// Cantidad de videos que finalizaron (completados, cancelados o fallidos)
    var processedCount: Int {
        items.filter { $0.status == .completed || $0.status == .cancelled || isFailed($0.status) }.count
    }

    /// Progreso general del lote (0.0 a 1.0) excluyendo los videos cancelados
    var globalProgress: Double {
        let activeItems = items.filter { $0.status != .cancelled }
        guard !activeItems.isEmpty else { return 0.0 }
        let total = activeItems.reduce(0.0) { sum, item in
            switch item.status {
            case .completed: return sum + 1.0
            case .converting: return sum + item.progress
            case .failed: return sum + 1.0
            default: return sum + 0.0
            }
        }
        return min(1.0, max(0.0, total / Double(activeItems.count)))
    }

    /// Tiempo total restante estimado formateado en horas y minutos naturales
    var formattedTotalRemainingTime: String {
        guard screenState == .converting else { return "0 minutos restantes" }

        // Si tenemos un item convirtiendo con ETA activo
        let activeETA = items.first(where: { $0.status == .converting })?.etaSeconds ?? 0.0

        // Estimar el tiempo de los videos pendientes en base a la duración
        let pendingDuration = items.filter { $0.status == .ready || $0.status == .queued }.reduce(0.0) { $0 + $1.durationSeconds }
        let estimatedPendingSeconds = pendingDuration * 0.40 // ratio promedio de codificación en Apple Silicon
        let totalSeconds = activeETA + estimatedPendingSeconds

        if totalSeconds <= 60 {
            return "Menos de 1 minuto restante"
        } else {
            let totalMinutes = Int(ceil(totalSeconds / 60.0))
            if totalMinutes >= 60 {
                let hours = totalMinutes / 60
                let minutes = totalMinutes % 60
                let hourLabel = hours == 1 ? "1 hora" : "\(hours) horas"
                if minutes == 0 {
                    return "\(hourLabel) restante\(hours == 1 ? "" : "s")"
                } else {
                    let minLabel = minutes == 1 ? "1 minuto" : "\(minutes) minutos"
                    return "\(hourLabel) y \(minLabel) restantes"
                }
            } else {
                return totalMinutes == 1 ? "1 minuto restante" : "\(totalMinutes) minutos restantes"
            }
        }
    }

    // MARK: - Propiedades Computadas de Métricas Finales (CompletedView)

    /// Lista de videos procesados exitosamente
    var completedItems: [VideoItem] {
        items.filter { $0.status == .completed }
    }

    /// Cantidad de videos completados con éxito
    var completedVideosCount: Int {
        completedItems.count
    }

    /// Suma del tamaño original en bytes de los videos completados
    var totalOriginalBytes: Int64 {
        completedItems.reduce(0) { $0 + $1.fileSizeBytes }
    }

    /// Suma del tamaño final real en bytes de los videos completados
    var totalFinalBytes: Int64 {
        completedItems.reduce(0) { $0 + ($1.finalSizeBytes ?? $1.fileSizeBytes) }
    }

    /// Total de bytes ahorrados gracias a la compresión (mínimo 0)
    var totalSavedBytes: Int64 {
        max(0, totalOriginalBytes - totalFinalBytes)
    }

    /// Indica si hubo una reducción de almacenamiento medible
    var hasStorageSavings: Bool {
        totalSavedBytes > 0
    }

    /// Formato compacto de bytes para coincidir con Figma (ej. "10GB", "850MB", "1.4GB")
    func formatBytesCompact(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useGB, .useMB, .useKB]
        formatter.includesUnit = true
        formatter.isAdaptive = true
        let formatted = formatter.string(fromByteCount: bytes)
        return formatted.replacingOccurrences(of: " ", with: "")
    }

    /// Reducción formateada compacta (ej. "10GB")
    var formattedTotalSaved: String {
        formatBytesCompact(totalSavedBytes)
    }

    /// Peso total original formateado compacto (ej. "20GB")
    var formattedTotalOriginal: String {
        formatBytesCompact(totalOriginalBytes)
    }

    /// Peso total final real formateado compacto (ej. "10GB")
    var formattedTotalFinal: String {
        formatBytesCompact(totalFinalBytes)
    }

    private func isFailed(_ status: VideoStatus) -> Bool {
        if case .failed = status { return true }
        return false
    }

    // MARK: - Ingesta de Archivos y Carpetas

    /// Ingesta una lista de URLs (archivos o carpetas) provenientes de Drag & Drop o NSOpenPanel.
    func ingestURLs(_ urls: [URL]) async {
        guard !urls.isEmpty else { return }

        // Si había un resumen de lote previo, limpiarlo de inmediato
        lastBatchMetrics = nil

        // Recolectar archivos candidatos recursivamente (sin límite máximo de videos)
        let candidateURLs = collectVideoFiles(from: urls)
        guard !candidateURLs.isEmpty else { return }

        // Cancelar timer de error si estaba activo
        cancelLimitExceededTimer()

        // Entrar en estado de importación activa
        uiState = .importing

        // Inspeccionar candidatos en paralelo con TaskGroup
        let inspectedItems = await inspectCandidateFiles(candidateURLs)

        // Agregar los videos válidos a la lista (sin filtrar duplicados según especificación)
        items.append(contentsOf: inspectedItems)

        // Validar al agregar qué videos ya existen por nombre en la Papelera
        refreshTrashDetection()

        // Actualizar estado final de la vista
        if !items.isEmpty {
            uiState = .readyToConvert
        } else {
            uiState = .idle
        }

        // Devolver el foco a la app tras la carga de videos
        bringAppToFront()
    }

    /// Videos agrupados por carpeta padre preservando el orden de aparición
    var groupedItems: [VideoFolderGroup] {
        var folderOrder: [String] = []
        var folderNames: [String: String] = [:]
        var entriesByFolder: [String: [VideoFolderEntry]] = [:]

        for (idx, item) in items.enumerated() {
            let path = item.sourceFolderPath
            if entriesByFolder[path] == nil {
                folderOrder.append(path)
                folderNames[path] = item.sourceFolderName
                entriesByFolder[path] = []
            }
            entriesByFolder[path]?.append(VideoFolderEntry(globalIndex: idx + 1, item: item))
        }

        return folderOrder.enumerated().map { groupOffset, path in
            VideoFolderGroup(
                id: path,
                folderName: folderNames[path] ?? "Carpeta",
                folderIndex: groupOffset + 1,
                entries: entriesByFolder[path] ?? []
            )
        }
    }

    /// Videos 4K+ agrupados por carpeta padre preservando el orden de aparición e índices globales
    var grouped4KItems: [VideoFolderGroup] {
        var folderOrder: [String] = []
        var folderNames: [String: String] = [:]
        var entriesByFolder: [String: [VideoFolderEntry]] = [:]

        for (idx, item) in items.enumerated() where item.is4KOrHigher {
            let path = item.sourceFolderPath
            if entriesByFolder[path] == nil {
                folderOrder.append(path)
                folderNames[path] = item.sourceFolderName
                entriesByFolder[path] = []
            }
            entriesByFolder[path]?.append(VideoFolderEntry(globalIndex: idx + 1, item: item))
        }

        return folderOrder.enumerated().map { groupOffset, path in
            VideoFolderGroup(
                id: path,
                folderName: folderNames[path] ?? "Carpeta",
                folderIndex: groupOffset + 1,
                entries: entriesByFolder[path] ?? []
            )
        }
    }

    /// Videos detectados en Papelera agrupados por carpeta padre preservando el orden de aparición e índices globales
    var groupedTrashItems: [VideoFolderGroup] {
        var folderOrder: [String] = []
        var folderNames: [String: String] = [:]
        var entriesByFolder: [String: [VideoFolderEntry]] = [:]

        for (idx, item) in items.enumerated() where item.isAlreadyInTrash {
            let path = item.sourceFolderPath
            if entriesByFolder[path] == nil {
                folderOrder.append(path)
                folderNames[path] = item.sourceFolderName
                entriesByFolder[path] = []
            }
            entriesByFolder[path]?.append(VideoFolderEntry(globalIndex: idx + 1, item: item))
        }

        return folderOrder.enumerated().map { groupOffset, path in
            VideoFolderGroup(
                id: path,
                folderName: folderNames[path] ?? "Carpeta",
                folderIndex: groupOffset + 1,
                entries: entriesByFolder[path] ?? []
            )
        }
    }

    /// Actualiza la marca `isAlreadyInTrash` en todos los videos de la cola comparando por nombre con la Papelera
    func refreshTrashDetection() {
        let urls = items.map { $0.sourceURL }
        let trashBaseNames = TrashInspector.collectTrashBaseNames(for: urls)
        for idx in items.indices {
            let inTrash = TrashInspector.isVideoInTrash(fileName: items[idx].fileName, trashBaseNames: trashBaseNames)
            items[idx].isAlreadyInTrash = inTrash
        }
    }

    /// Evalúa validaciones previas (Papelera -> 4K+) antes de iniciar la conversión
    func requestStartConversion() {
        guard !items.isEmpty else { return }

        // 1. Revalidar la Papelera justo al pulsar PROCESAR
        refreshTrashDetection()

        if items.contains(where: { $0.isAlreadyInTrash }) {
            withAnimation(.easeInOut(duration: 0.25)) {
                isShowingTrashModal = true
            }
            return
        }

        // 2. Continuar con validación de videos 4K+ o iniciar procesamiento
        proceedTo4KOrStart()
    }

    /// Actualiza la preferencia individual de reprocesamiento para un video ya existente en la Papelera
    func setReprocessIfInTrash(id: UUID, enabled: Bool) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].shouldReprocessIfInTrash = enabled
    }

    /// Cierra el modal de videos en Papelera sin iniciar el procesamiento
    func cancelTrashModal() {
        withAnimation(.easeInOut(duration: 0.2)) {
            isShowingTrashModal = false
        }
    }

    /// Aplica la selección del modal de Papelera (omite los no marcados) y continúa hacia 4K+ o procesamiento
    func confirmTrashModalAndContinue() {
        withAnimation(.easeInOut(duration: 0.2)) {
            isShowingTrashModal = false
        }

        // Omitir de la cola los videos que ya están en Papelera y el usuario decidió NO reprocesar
        items.removeAll { $0.isAlreadyInTrash && !$0.shouldReprocessIfInTrash }

        guard !items.isEmpty else {
            uiState = .idle
            return
        }

        proceedTo4KOrStart()
    }

    /// Evalúa si debe mostrarse el modal de confirmación 4K+ o iniciar la conversión directamente
    private func proceedTo4KOrStart() {
        let has4KToConfirm = options.shouldCompress
            && options.outputFormat != .mp3
            && items.contains(where: { $0.is4KOrHigher })

        if has4KToConfirm {
            withAnimation(.easeInOut(duration: 0.25)) {
                isShowing4KModal = true
            }
        } else {
            startConversion()
        }
    }

    /// Actualiza la preferencia individual de compresión 4K -> 1080p para un video
    func setDownscale4K(id: UUID, enabled: Bool) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].downscale4KTo1080p = enabled
    }

    /// Cierra el modal 4K+ sin iniciar el procesamiento
    func cancel4KModal() {
        withAnimation(.easeInOut(duration: 0.2)) {
            isShowing4KModal = false
        }
    }

    /// Confirma la selección del modal 4K+ e inicia el procesamiento del lote
    func confirm4KModalAndStart() {
        withAnimation(.easeInOut(duration: 0.2)) {
            isShowing4KModal = false
        }
        startConversion()
    }

    /// Dispara el selector nativo de macOS para elegir múltiples carpetas o videos
    func openFolderPicker() {
        guard uiState != .importing else { return }

        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.message = "Selecciona una o más carpetas o videos."
        panel.prompt = "Seleccionar"

        var allowedTypes: [UTType] = [
            .movie,
            .video,
            .quickTimeMovie,
            .mpeg4Movie,
            .avi,
            .mpeg2TransportStream
        ]
        if let tsType = UTType(filenameExtension: "ts") {
            allowedTypes.append(tsType)
        }
        if let mkvType = UTType(filenameExtension: "mkv") {
            allowedTypes.append(mkvType)
        }
        if let webmType = UTType(filenameExtension: "webm") {
            allowedTypes.append(webmType)
        }
        panel.allowedContentTypes = allowedTypes

        if panel.runModal() == .OK {
            let selectedURLs = panel.urls
            Task {
                await self.ingestURLs(selectedURLs)
            }
        }
    }

    /// Restaura las opciones de configuración del lote a sus valores por defecto
    func resetOptions() {
        options = ConversionOptions()
    }

    /// Vacía la cola y regresa la aplicación al estado inicial (.idle) con opciones por defecto
    func clearQueue() {
        cancelLimitExceededTimer()
        conversionTask?.cancel()
        conversionTask = nil
        currentProcessingId = nil
        endProcessingActivity()
        resetOptions()
        transitionToDropzone(clearingItems: true)
    }

    /// Acción de cancelación del lote desde la vista de confirmación
    func cancelBatch() {
        clearQueue()
    }

    /// Reinicia la cola y regresa a la vista Dropzone desde la pantalla de éxito
    func convertMoreVideos() {
        clearQueue()
    }

    // MARK: - Motor de Conversión Secuencial (Fase 5)

    /// Inicia el procesamiento secuencial del lote
    func startConversion() {
        guard !items.isEmpty else { return }

        isPausingForLater = false
        isCancellingAll = false
        isSessionPaused = false

        // Actualizar extensión de salida en cada item según las opciones seleccionadas
        for i in items.indices {
            items[i].targetExtension = options.outputFormat.fileExtension
            items[i].status = .queued
            items[i].progress = 0.0
            items[i].etaSeconds = nil
        }

        // Guardar checkpoint inmediato en disco para resiliencia ante cierre forzado o "Continuar después"
        saveSessionCheckpoint()

        screenState = .converting

        conversionTask?.cancel()
        conversionTask = Task {
            await self.processQueue()
        }
    }

    /// Procesa secuencialmente cada video de la cola (1 a la vez)
    private func processQueue() async {
        beginProcessingActivity()
        defer { endProcessingActivity() }

        while !Task.isCancelled {
            // Buscar el siguiente ítem que esté en espera
            guard let nextIndex = items.firstIndex(where: { $0.status == .queued || $0.status == .ready }) else {
                break
            }

            let item = items[nextIndex]
            let itemId = item.id
            currentProcessingId = itemId
            items[nextIndex].status = .converting

            do {
                // Si el video es 4K+, el usuario eligió NO bajarlo a 1080p y ya está en el formato destino,
                // conservar el original intacto sin recomprimir ni inflar peso
                if item.is4KOrHigher
                    && options.shouldCompress
                    && options.outputFormat != .mp3
                    && !item.downscale4KTo1080p
                    && item.originalExtension.lowercased() == options.outputFormat.fileExtension.lowercased() {
                    if let idx = items.firstIndex(where: { $0.id == itemId }) {
                        items[idx].actualOutputBytes = item.fileSizeBytes
                        items[idx].progress = 1.0
                        items[idx].etaSeconds = 0.0
                        items[idx].status = .completed
                    }
                    continue
                }

                // 1. Ejecutar FFmpeg con streaming de progreso
                let tempURL = try await processor.process(
                    item: item,
                    options: options,
                    onProgress: { [weak self] progress, eta, estBytes in
                        Task { @MainActor [weak self] in
                            guard let self = self,
                                  let idx = self.items.firstIndex(where: { $0.id == itemId }) else { return }
                            self.items[idx].progress = progress
                            self.items[idx].etaSeconds = eta
                            if let est = estBytes {
                                self.items[idx].estimatedOutputBytes = est
                            }
                        }
                    }
                )

                // 2. Validar integridad técnica y enviar original a la Papelera de macOS
                let effectiveCompress = item.shouldApplyCompression(userOption: options.shouldCompress)
                let finalURL = try await FileTrashManager.finalizeConversion(
                    for: item,
                    tempURL: tempURL,
                    isAudioOnly: options.outputFormat == .mp3,
                    isCompression: effectiveCompress
                )

                // 3. Obtener peso final real del archivo generado
                let finalSize = (try? FileManager.default.attributesOfItem(atPath: finalURL.path)[.size] as? Int64) ?? item.fileSizeBytes

                if let idx = items.firstIndex(where: { $0.id == itemId }) {
                    items[idx].actualOutputBytes = finalSize
                    items[idx].progress = 1.0
                    items[idx].etaSeconds = 0.0
                    items[idx].status = .completed
                }

            } catch is CancellationError {
                if let idx = items.firstIndex(where: { $0.id == itemId }) {
                    items[idx].status = .cancelled
                }
            } catch {
                if let idx = items.firstIndex(where: { $0.id == itemId }) {
                    if let procErr = error as? VideoProcessingError, case .cancelled = procErr {
                        items[idx].status = .cancelled
                    } else {
                        let fullError = error.localizedDescription
                        items[idx].failureLog = fullError
                        items[idx].status = .failed(fullError)
                    }
                }
            }

            // Persistir progreso tras cada video para sobrevivir a cierres inesperados o forzados
            if !isPausingForLater && !isCancellingAll {
                saveSessionCheckpoint()
            }
        }

        currentProcessingId = nil

        // Si el usuario eligió "Continuar después" o "Cancelar todo", esos flujos ya gestionan el cierre/transición
        if isPausingForLater || isCancellingAll {
            return
        }

        // Lote completado normalmente: limpiar cualquier sesión guardada previamente
        SessionPersistenceManager.clear()

        // Guardar métricas del lote finalizado para la pantalla Dropzone unificada
        let saved = self.totalSavedBytes
        let count = self.completedVideosCount
        let original = self.totalOriginalBytes
        let final = self.totalFinalBytes
        let hasSavings = self.hasStorageSavings
        let formattedSaved = self.formattedTotalSaved
        let formattedOriginal = self.formattedTotalOriginal
        let formattedFinal = self.formattedTotalFinal

        if count > 0 {
            self.lastBatchMetrics = LastBatchMetrics(
                completedVideosCount: count,
                totalOriginalBytes: original,
                totalFinalBytes: final,
                totalSavedBytes: saved,
                formattedTotalSaved: formattedSaved,
                formattedTotalOriginal: formattedOriginal,
                formattedTotalFinal: formattedFinal,
                hasStorageSavings: hasSavings
            )
        }

        // Disparar notificación nativa de conclusión de lote (silenciosa en segundo plano, sin robar foco)
        NotificationManager.shared.sendBatchCompletedNotification(
            completedCount: count,
            savedBytes: saved,
            savedFormatted: formattedSaved
        )

        // Transicionar de forma atómica a la Dropzone unificada con métricas y limpiar la cola
        self.transitionToDropzone(clearingItems: true)
    }

    /// Actualiza en un solo paso atómico en @MainActor la transición de regreso a Dropzone
    private func transitionToDropzone(clearingItems: Bool) {
        if clearingItems {
            self.items.removeAll()
        }
        self.uiState = .idle
        self.screenState = .dropzone
    }

    /// Declara una actividad de usuario en macOS para evitar App Nap durante lotes largos en segundo plano
    private func beginProcessingActivity() {
        guard processingActivity == nil else { return }
        processingActivity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep],
            reason: "Procesando lote de videos en OneStepConverter"
        )
    }

    /// Libera de forma idempotente la actividad declarada en ProcessInfo
    private func endProcessingActivity() {
        guard let activity = processingActivity else { return }
        ProcessInfo.processInfo.endActivity(activity)
        processingActivity = nil
    }

    /// Persiste un snapshot actualizado del lote en curso (memoria corta en JSON)
    private func saveSessionCheckpoint() {
        guard !items.isEmpty else { return }
        SessionPersistenceManager.save(items: items, options: options)
    }

    /// Cancela un ítem individual de la cola (detiene inmediatamente ffmpeg si está en proceso)
    func cancelItem(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }

        if items[index].status == .converting {
            items[index].status = .cancelled
            items[index].progress = 0.0
            items[index].etaSeconds = nil
            saveSessionCheckpoint()
            Task {
                await processor.cancel()
            }
        } else if items[index].status == .queued || items[index].status == .ready {
            items[index].status = .cancelled
            items[index].progress = 0.0
            items[index].etaSeconds = nil
            saveSessionCheckpoint()
        }
    }

    /// Cancela todo el lote en curso, detiene ffmpeg y vuelve a la Dropzone preservando métricas de los ya completados
    func cancelAll() {
        isCancellingAll = true
        isSessionPaused = false
        conversionTask?.cancel()
        conversionTask = nil
        currentProcessingId = nil
        SessionPersistenceManager.clear()

        // Marcar todos los videos pendientes o en conversión como cancelados
        for idx in items.indices {
            if items[idx].status == .converting || items[idx].status == .queued || items[idx].status == .ready {
                items[idx].status = .cancelled
                items[idx].progress = 0.0
                items[idx].etaSeconds = nil
            }
        }

        // Preservar métricas si ya se habían completado videos antes de cancelar todo
        let count = self.completedVideosCount
        if count > 0 {
            self.lastBatchMetrics = LastBatchMetrics(
                completedVideosCount: count,
                totalOriginalBytes: self.totalOriginalBytes,
                totalFinalBytes: self.totalFinalBytes,
                totalSavedBytes: self.totalSavedBytes,
                formattedTotalSaved: self.formattedTotalSaved,
                formattedTotalOriginal: self.formattedTotalOriginal,
                formattedTotalFinal: self.formattedTotalFinal,
                hasStorageSavings: self.hasStorageSavings
            )
        }

        Task {
            await processor.cancel()
            await MainActor.run {
                self.endProcessingActivity()
                self.transitionToDropzone(clearingItems: true)
                self.isCancellingAll = false
            }
        }
    }

    /// Detiene el video en curso, guarda el progreso inmediatamente en JSON y cierra la aplicación
    func continueLaterAndQuit() {
        isPausingForLater = true
        conversionTask?.cancel()
        conversionTask = nil
        currentProcessingId = nil
        endProcessingActivity()

        // Revertir cualquier video en proceso activo a .queued para reanudarlo limpio después
        for idx in items.indices {
            if items[idx].status == .converting {
                items[idx].status = .queued
                items[idx].progress = 0.0
                items[idx].etaSeconds = nil
            }
        }

        // Guardar sincrónicamente ANTES de cancelar/cerrar para garantizar persistencia incluso ante cierre forzado
        SessionPersistenceManager.save(items: self.items, options: self.options)

        Task {
            await processor.cancel()
            await MainActor.run {
                NSApplication.shared.terminate(nil)
            }
        }
    }

    /// Reanuda una sesión restaurada desde "Continuar después"
    func resumeSavedSession() {
        guard isSessionPaused else { return }
        isSessionPaused = false
        isPausingForLater = false
        isCancellingAll = false

        conversionTask?.cancel()
        conversionTask = Task {
            await self.processQueue()
        }
    }

    /// Restaura automáticamente una sesión guardada al iniciar la aplicación si aún hay videos pendientes válidos
    private func restoreSavedSessionIfNeeded() {
        guard let session = SessionPersistenceManager.load() else { return }
        let fileManager = FileManager.default

        var restoredItems: [VideoItem] = []
        for persisted in session.items {
            let item = persisted.toVideoItem()
            // Para videos pendientes, validar que el archivo siga existiendo en disco
            if item.status == .queued || item.status == .ready {
                if fileManager.fileExists(atPath: item.sourceURL.path) {
                    restoredItems.append(item)
                }
            } else {
                // Conservar completados, cancelados o fallidos para mostrar el contexto exacto
                restoredItems.append(item)
            }
        }

        let hasPending = restoredItems.contains(where: { $0.status == .queued || $0.status == .ready })
        guard hasPending else {
            SessionPersistenceManager.clear()
            return
        }

        self.options = session.options.toConversionOptions()
        self.items = restoredItems
        self.isSessionPaused = true
        self.screenState = .converting
    }

    /// Elimina un ítem de la lista (para videos completados o descartados)
    func removeItem(id: UUID) {
        items.removeAll(where: { $0.id == id })
        if items.isEmpty {
            SessionPersistenceManager.clear()
            transitionToDropzone(clearingItems: false)
        }
    }

    // MARK: - Manejo de Estado de Límite Excedido (6 segundos)

    private func triggerLimitExceeded() {
        stateBeforeExceeded = items.isEmpty ? .idle : .readyToConvert

        cancelLimitExceededTimer()
        uiState = .limitExceeded

        limitExceededTimerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard let self = self, !Task.isCancelled else { return }
            if self.uiState == .limitExceeded {
                self.uiState = self.stateBeforeExceeded
            }
        }
    }

    private func cancelLimitExceededTimer() {
        limitExceededTimerTask?.cancel()
        limitExceededTimerTask = nil
    }

    // MARK: - Utilidades de Escaneo e Inspección

    private func collectVideoFiles(from urls: [URL]) -> [URL] {
        var results: [URL] = []
        let fileManager = FileManager.default

        for url in urls {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
                continue
            }

            if isDirectory.boolValue {
                guard let enumerator = fileManager.enumerator(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                ) else {
                    continue
                }

                for case let fileURL as URL in enumerator {
                    if isCandidateVideoFile(fileURL) {
                        results.append(fileURL)
                    }
                }
            } else {
                if isCandidateVideoFile(url) {
                    results.append(url)
                }
            }
        }

        return results
    }

    private func isCandidateVideoFile(_ url: URL) -> Bool {
        let fileName = url.lastPathComponent
        if fileName.hasPrefix(".") { return false }
        if fileName.contains("_onestep_temp") { return false }

        let ext = url.pathExtension.lowercased()
        return supportedExtensions.contains(ext)
    }

    private func inspectCandidateFiles(_ urls: [URL]) async -> [VideoItem] {
        await withTaskGroup(of: VideoItem?.self) { group in
            for fileURL in urls {
                group.addTask {
                    do {
                        let metadata = try await VideoInspector.inspect(fileURL: fileURL)
                        return VideoItem(
                            sourceURL: fileURL,
                            fileName: fileURL.deletingPathExtension().lastPathComponent,
                            originalExtension: fileURL.pathExtension.lowercased(),
                            fileSizeBytes: metadata.fileSizeBytes,
                            durationSeconds: metadata.durationSeconds,
                            videoCodec: metadata.videoCodec,
                            audioCodec: metadata.audioCodec,
                            width: metadata.width,
                            height: metadata.height,
                            status: .ready
                        )
                    } catch {
                        return nil
                    }
                }
            }

            var validItems: [VideoItem] = []
            for await item in group {
                if let item = item {
                    validItems.append(item)
                }
            }
            return validItems
        }
    }

    /// Pone el foco del sistema en la aplicación y activa su ventana principal
    func bringAppToFront() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        let mainWindow = NSApplication.shared.windows.first(where: { $0.canBecomeKey && !($0 is NSPanel) })
            ?? NSApplication.shared.windows.first(where: { $0.canBecomeKey })
            ?? NSApplication.shared.windows.first
        mainWindow?.makeKeyAndOrderFront(nil)
    }
}
