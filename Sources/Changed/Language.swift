import Foundation

enum Language {
    // IDs are the one-based positions in Changed's Scene_Lang.
    static let ids = ["zh-Hans":1, "zh-Hant":2, "en":3, "ja":4, "ko":5,
                      "pt":6, "ru":7, "es":8, "th":9, "fr":10, "pl":11]

    static func select(_ preferences: [String]) -> String {
        for tag in preferences {
            let parts = tag.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" })
            guard let code = parts.first else { continue }
            if code == "zh" {
                if parts.contains("hans") { return "zh-Hans" }
                let traditional = parts.contains { ["hant", "hk", "tw", "mo"].contains($0) }
                return traditional ? "zh-Hant" : "zh-Hans"
            }
            if ids[String(code)] != nil { return String(code) }
        }
        return "en"
    }

    static func sync(game: URL, preferences: [String]) throws {
        let locale = select(preferences)
        let marker = game.appendingPathComponent(".system-language")
        let file = game.appendingPathComponent("Audio/lang.txt")
        let previous = try? String(contentsOf: marker, encoding: .utf8)
        let current = try? String(contentsOf: file, encoding: .utf8)
        // Preserve the game's own manual selection between system changes.
        if previous == locale, let current, ids.values.contains(where: { String($0) == current }) { return }
        guard let id = ids[locale] else { return }
        try Data(String(id).utf8).write(to: file, options: .atomic)
        try Data(locale.utf8).write(to: marker, options: .atomic)
    }
}
