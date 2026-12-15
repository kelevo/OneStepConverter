//
//  VideoItem.swift
//  OneStepConverter
//
//  Modelo que representa un archivo de video en la cola de procesamiento.
//

import Foundation

nonisolated enum VideoStatus: Equatable, Sendable {
    case queued
    case inspecting
    case ready
    case converting
    case completed
    case cancelled
    case failed(String)
}

nonisolated struct VideoItem: Identifiable, Sendable {
    let id: UUID
    let sourceURL: URL
    let fileName: String
    let originalExtension: String
    let fileSizeBytes: Int64
    let durationSeconds: Double
    let videoCodec: String
    let audioCodec: String
    let width: Int
    let height: Int
    var downscale4KTo1080p: Bool
    var isAlreadyInTrash: Bool
    var shouldReprocessIfInTrash: Bool
    var status: VideoStatus
    var progress: Double
    var etaSeconds: Double?
    var targetExtension: String
    var estimatedOutputBytes: Int64?
    var actualOutputBytes: Int64?
    var failureLog: String?

    init(
        id: UUID = UUID(),
        sourceURL: URL,
        fileName: String,
        originalExtension: String,
        fileSizeBytes: Int64,
        durationSeconds: Double,
        videoCodec: String,
        audioCodec: String,
        width: Int = 0,
        height: Int = 0,
        downscale4KTo1080p: Bool = true,
        isAlreadyInTrash: Bool = false,
        shouldReprocessIfInTrash: Bool = false,
        status: VideoStatus = .ready,
        progress: Double = 0.0,
        etaSeconds: Double? = nil,
        targetExtension: String = "mp4",
        estimatedOutputBytes: Int64? = nil,
        actualOutputBytes: Int64? = nil,
        failureLog: String? = nil
    ) {
        self.id = id
        self.sourceURL = sourceURL
        self.fileName = fileName
        self.originalExtension = originalExtension
        self.fileSizeBytes = fileSizeBytes
        self.durationSeconds = durationSeconds
        self.videoCodec = videoCodec
        self.audioCodec = audioCodec
        self.width = width
        self.height = height
        self.downscale4KTo1080p = downscale4KTo1080p
        self.isAlreadyInTrash = isAlreadyInTrash
        self.shouldReprocessIfInTrash = shouldReprocessIfInTrash
        self.status = status
        self.progress = progress
        self.etaSeconds = etaSeconds
        self.targetExtension = targetExtension
        self.estimatedOutputBytes = estimatedOutputBytes
        self.actualOutputBytes = actualOutputBytes
        self.failureLog = failureLog
    }

    /// Indica si el video tiene resolución 4K o superior (horizontal o vertical)
    var is4KOrHigher: Bool {
        max(width, height) >= 3840 || min(width, height) >= 2160
    }

    /// Etiqueta legible de resolución alta ("8K", "5K", "4K") o nil si es menor a 4K
    var resolutionLabel: String? {
        let longest = max(width, height)
        if longest >= 7680 { return "8K" }
        if longest >= 5120 { return "5K" }
        if is4KOrHigher { return "4K" }
        return nil
    }

    /// Ruta absoluta de la carpeta padre del archivo original
    var sourceFolderPath: String {
        sourceURL.deletingLastPathComponent().path
    }

    /// Nombre visible de la carpeta padre del archivo original
    var sourceFolderName: String {
        let name = sourceURL.deletingLastPathComponent().lastPathComponent
        return name.isEmpty ? "Carpeta" : name
    }

    /// URL temporal de procesamiento en la misma carpeta origen
    var temporaryOutputURL: URL {
        sourceURL
            .deletingLastPathComponent()
            .appendingPathComponent("\(fileName)_onestep_temp.\(targetExtension)")
    }

    /// URL final tras renombrar el temporal
    var finalOutputURL: URL {
        sourceURL
            .deletingLastPathComponent()
            .appendingPathComponent("\(fileName).\(targetExtension)")
    }

    /// Formato legible del tamaño original (ej. "1.2 GB" o "450 MB")
    var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    /// Formato legible del tamaño estimado comprimido
    var formattedEstimatedFileSize: String? {
        guard let bytes = estimatedOutputBytes, bytes > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    /// Formato legible del tamaño final real comprimido
    var formattedActualFileSize: String? {
        guard let bytes = actualOutputBytes, bytes > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    /// Alias directo a actualOutputBytes para claridad semántica
    var finalSizeBytes: Int64? {
        actualOutputBytes
    }

    /// Formato legible de duración (ej. "02:45" o "1:15:30")
    var formattedDuration: String {
        let totalSeconds = Int(durationSeconds)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    /// Formato legible en español natural del ETA restante (ej. "Restan 1 hora y 10 minutos", "Restan 2 minutos", "Restan 35 segundos")
    var formattedETA: String {
        guard let seconds = etaSeconds, seconds > 0 else {
            return progress > 0 ? "Calculando..." : "En espera"
        }

        let totalSecs = Int(seconds)
        if totalSecs >= 3600 {
            let totalMins = (totalSecs + 30) / 60
            let hours = totalMins / 60
            let minutes = totalMins % 60
            let hourLabel = hours == 1 ? "1 hora" : "\(hours) horas"
            if minutes == 0 {
                return hours == 1 ? "Resta 1 hora" : "Restan \(hours) horas"
            } else {
                let minLabel = minutes == 1 ? "1 minuto" : "\(minutes) minutos"
                return "Restan \(hourLabel) y \(minLabel)"
            }
        } else if totalSecs >= 60 {
            let minutes = (totalSecs + 30) / 60
            return minutes == 1 ? "Resta 1 minuto" : "Restan \(minutes) minutos"
        } else {
            return totalSecs == 1 ? "Resta 1 segundo" : "Restan \(max(1, totalSecs)) segundos"
        }
    }

    /// Umbral mínimo de tamaño de archivo para aplicar compresión: 300 MB
    static let compressionThresholdBytes: Int64 = 300 * 1024 * 1024

    /// Determina si este archivo califica para compresión según la opción del usuario y la regla de 300 MB.
    /// - Nota: La regla de 300 MB aplica exclusivamente a la compresión. Si el usuario selecciona
    ///   el modo CONVERTIR (`userOption == false`), devuelve siempre `false` para procesar la conversión
    ///   de todos los videos sin distinción de tamaño ni aumento de peso.
    func shouldApplyCompression(userOption: Bool) -> Bool {
        guard userOption else { return false }
        if is4KOrHigher && !downscale4KTo1080p {
            return false
        }
        return fileSizeBytes >= VideoItem.compressionThresholdBytes
    }
}
