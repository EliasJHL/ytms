import SwiftUI
import UIKit

/// Settings › Diagnostics: the Mac's report, cut to what an iPhone has. The app, iOS, the settings, the account
/// as counts, the player, then the log's last lines; the log is redacted as it's written, songs are numbered.
@MainActor
enum DiagnosticReport {
    private static let settingKeys = ["reportHistory", "restrictedMode", "autoplay", "lyricsSource", "downloadLyrics"]

    static func make(player: Player, account: Account) async -> String {
        let info = Bundle.main.infoDictionary ?? [:]
        let defaults = UserDefaults.standard
        let facts: [(String, JSONValue)] = [
            ("report", "ytms diagnostics"),
            ("created", .string(Date.now.formatted(.iso8601))),
            ("app", [
                "version": .string(info["CFBundleShortVersionString"] as? String ?? "?"),
                "build": .string(info["CFBundleVersion"] as? String ?? "?")
            ]),
            ("iPhone", [
                "iOS": .string(UIDevice.current.systemVersion),
                "model": .string(model),
                "locale": .string(Locale.current.identifier)
            ]),
            ("settings", .object(settingKeys.map { ($0, defaults.object(forKey: $0).map(JSONValue.init) ?? "default") })),
            ("account", [
                "signedIn": .bool(account.isSignedIn),
                "premium": account.current?.isPremium.map(JSONValue.bool) ?? .null,
                "accounts": .int(account.accounts.count)
            ]),
            ("player", [
                "state": .string(player.isPlaying ? "playing" : player.current == nil ? "stopped" : "paused"),
                "song": player.current.map { .string($0.logged) } ?? .null,
                "queue": .int(player.queue.count),
                "lastError": player.lastError.map { .string(DiagnosticLog.redact($0, secrets: [])) } ?? .null
            ])
        ]
        let lines = await DiagnosticLog.shared.lines(last: 200)
        let json = JSONValue.object(facts + [("log", .array(lines.map(JSONValue.string)))]).rendered()
        return DiagnosticLog.songs(in: json, titles: false)
    }

    /// "iPhone14,7", as the hardware names itself.
    private static var model: String {
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}
