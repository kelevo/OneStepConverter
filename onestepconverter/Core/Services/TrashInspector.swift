//
//  TrashInspector.swift
//  OneStepConverter
//
//  Inspecciona la Papelera local (~/.Trash) y las papeleras de volúmenes externos
//  para detectar videos que ya fueron procesados previamente por nombre.
//

import Foundation

nonisolated enum TrashInspector {
    /// Recolecta los nombres base (sin extensión, en minúsculas) de todos los archivos presentes
    /// en la Papelera local y en las papeleras de los volúmenes donde residen las URLs indicadas.
    static func collectTrashBaseNames(for urls: [URL]) -> Set<String> {
        let fileManager = FileManager.default
        var trashDirs = Set<URL>()

        // 1. Papelera local del usuario (~/.Trash)
        let localTrash = fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
        if fileManager.fileExists(atPath: localTrash.path) {
            trashDirs.insert(localTrash.standardizedFileURL)
        }

        // 2. Papeleras correspondientes a cada volumen (incluyendo discos externos en /Volumes/<Disco>/.Trashes/<uid>)
        var seenRoots = Set<String>()
        for url in urls {
            let parent = url.deletingLastPathComponent()
            let rootKey = volumeKey(for: parent)
            if seenRoots.insert(rootKey).inserted {
                if let volTrash = try? fileManager.url(
                    for: .trashDirectory,
                    in: .userDomainMask,
                    appropriateFor: url,
                    create: false
                ), fileManager.fileExists(atPath: volTrash.path) {
                    trashDirs.insert(volTrash.standardizedFileURL)
                }
            }
        }

        var baseNames = Set<String>()
        for dir in trashDirs {
            guard let contents = try? fileManager.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for entry in contents {
                let rawBase = entry.deletingPathExtension().lastPathComponent
                let normalized = normalizeName(rawBase)
                if !normalized.isEmpty {
                    baseNames.insert(normalized)
                }
            }
        }

        return baseNames
    }

    /// Determina si un video coincide por nombre base con algún archivo existente en la Papelera
    static func isVideoInTrash(fileName: String, trashBaseNames: Set<String>) -> Bool {
        let normalized = normalizeName(fileName)
        guard !normalized.isEmpty else { return false }
        return trashBaseNames.contains(normalized)
    }

    /// Normaliza nombres eliminando espacios extremos y pasando a minúsculas
    private static func normalizeName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func volumeKey(for url: URL) -> String {
        let components = url.standardizedFileURL.pathComponents
        if components.count >= 3 && components[1] == "Volumes" {
            return "/Volumes/\(components[2])"
        }
        return "/"
    }
}
