import Foundation

enum Storage {
    // Stage a complete writable game directory. A failed copy can be retried
    // without replacing a player's existing save slots.
    static func prepare(source: URL, documents: URL) throws -> URL {
        let fm = FileManager.default
        let game = documents.appendingPathComponent("Changed")
        let marker = game.appendingPathComponent(".installed")
        let required = ["Game.ini", "Game.rgss2a", "Audio", "Fonts"]
        if !fm.fileExists(atPath: marker.path) {
            let stage = documents.appendingPathComponent(".install")
            if fm.fileExists(atPath: stage.path) { try fm.removeItem(at: stage) }
            try fm.createDirectory(at: stage, withIntermediateDirectories: true)
            for name in required {
                let item = source.appendingPathComponent(name)
                let copy = stage.appendingPathComponent(name)
                try fm.copyItem(at: item, to: copy)
                if name == "Game.ini" {
                    try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: copy.path)
                }
            }
            try fm.createDirectory(at: game, withIntermediateDirectories: true)
            for item in try fm.contentsOfDirectory(at: stage, includingPropertiesForKeys: nil) {
                let target = game.appendingPathComponent(item.lastPathComponent)
                if !fm.fileExists(atPath: target.path) {
                    try fm.moveItem(at: item, to: target)
                }
            }
            try fm.removeItem(at: stage)
            try Data().write(to: marker, options: .atomic)
        }
        for name in required {
            guard fm.fileExists(atPath: game.appendingPathComponent(name).path) else {
                throw NSError(domain: "Changed", code: 1, userInfo: [NSLocalizedDescriptionKey: NSLocalizedString("missing", comment: "") + " — " + name])
            }
        }
        return game
    }
}
