//
//  SessionPersistenceManager.swift
//  OneStepConverter
//
//  Persiste y restaura sesiones pausadas ("Continuar después") en Application Support.
//

import Foundation

nonisolated enum PersistedVideoStatus: String, Codable, Sendable {
    case queued
    case completed
    case cancelled
    case failed
}

nonisolated struct PersistedVideoItem: Codable, Sendable {
    let id: UUID
    let sourcePath: String
    let fileName: String
    let originalExtension: String
    let fileSizeBytes: Int64
    let durationSeconds: Double
    let videoCodec: String
    let audioCodec: String
    let width: Int
    let height: Int
    let downscale4KTo1080p: Bool
    let status: PersistedVideoStatus
    let failureReason: String?
    let targetExtension: String
    let actualOutputBytes: Int64?

    init(from item: VideoItem) {
        self.id = item.id
        self.sourcePath = item.sourceURL.path
        self.fileName = item.fileName
        self.originalExtension = item.originalExtension
        self.fileSizeBytes = item.fileSizeBytes
        self.durationSeconds = item.durationSeconds
        self.videoCodec = item.videoCodec
        self.audioCodec = item.audioCodec
        self.width = item.width
        self.height = item.height
        self.downscale4KTo1080p = item.downscale4KTo1080p
        self.targetExtension = item.targetExtension
        self.actualOutputBytes = item.actualOutputBytes

        switch item.status {
        case .completed:
            self.status = .completed
            self.failureReason = nil
        case .cancelled:
            self.status = .cancelled
            self.failureReason = nil
        case .failed(let reason):
            self.status = .failed
            self.failureReason = reason
        case .queued, .ready, .inspecting, .converting:
            self.status = .queued
            self.failureReason = nil
        }
    }

    func toVideoItem() -> VideoItem {
        let restoredStatus: VideoStatus
        let restoredProgress: Double
        switch status {
        case .completed:
            restoredStatus = .completed
            restoredProgress = 1.0
        case .cancelled:
            restoredStatus = .cancelled
            restoredProgress = 0.0
        case .failed:
            restoredStatus = .failed(failureReason ?? "Error desconocido")
            restoredProgress = 0.0
        case .queued:
            restoredStatus = .queued
            restoredProgress = 0.0
        }

        return VideoItem(
            id: id,
            sourceURL: URL(fileURLWithPath: sourcePath),
            fileName: fileName,
            originalExtension: originalExtension,
            fileSizeBytes: fileSizeBytes,
            durationSeconds: durationSeconds,
            videoCodec: videoCodec,
            audioCodec: audioCodec,
            width: width,
            height: height,
            downscale4KTo1080p: downscale4KTo1080p,
            status: restoredStatus,
            progress: restoredProgress,
            etaSeconds: nil,
            targetExtension: targetExtension,
            estimatedOutputBytes: nil,
            actualOutputBytes: actualOutputBytes,
            failureLog: failureReason
        )
    }
}

nonisolated struct PersistedConversionOptions: Codable, Sendable {
    let shouldCompress: Bool
    let isPrivateMode: Bool
    let outputFormatRaw: String

    init(from options: ConversionOptions) {
        self.shouldCompress = options.shouldCompress
        self.isPrivateMode = options.isPrivateMode
        self.outputFormatRaw = options.outputFormat.rawValue
    }

    func toConversionOptions() -> ConversionOptions {
        ConversionOptions(
            shouldCompress: shouldCompress,
            isPrivateMode: isPrivateMode,
            outputFormat: OutputFormat(rawValue: outputFormatRaw) ?? .mp4
        )
    }
}

nonisolated struct PersistedSession: Codable, Sendable {
    let savedAt: Date
    let options: PersistedConversionOptions
    let items: [PersistedVideoItem]
}

nonisolated enum SessionPersistenceManager {
    private static var sessionFileURL: URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = appSupport.appendingPathComponent("OneStepConverter", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("pending_session.json")
    }

    /// Guarda el estado actual de la cola y opciones para reanudar después
    static func save(items: [VideoItem], options: ConversionOptions) {
        guard let url = sessionFileURL else { return }
        let session = PersistedSession(
            savedAt: Date(),
            options: PersistedConversionOptions(from: options),
            items: items.map { PersistedVideoItem(from: $0) }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(session) {
            try? data.write(to: url, options: .atomic)
        }
    }

    /// Carga la sesión pendiente si existe
    static func load() -> PersistedSession? {
        guard let url = sessionFileURL,
              FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(PersistedSession.self, from: data)
    }

    /// Elimina cualquier sesión guardada
    static func clear() {
        guard let url = sessionFileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
