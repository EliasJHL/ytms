import CryptoKit
import Foundation

/// Replaces the installed ytms with a release: downloads this Mac's zip (`archive`), checks it against
/// its `.sha256`, unpacks it, confirms it's ytms at the expected version with an intact signature,
/// then swaps it in. Files ytms downloads itself get no quarantine flag (it isn't sandboxed and doesn't
/// set `LSFileQuarantineEnabled`), so the new copy opens without Gatekeeper's block, as with install.sh.
struct UpdateInstaller: Sendable {
    enum Failure: LocalizedError, Equatable {
        case notWritable(String)
        case checksumMismatch
        case badArchive
        case wrongApp
        case wrongVersion(String)
        case badSignature

        var errorDescription: String? {
            switch self {
            case .notWritable(let folder): "ytms can't replace itself in \(folder)."
            case .checksumMismatch: "The download didn't match its checksum."
            case .badArchive: "The download didn't contain ytms."
            case .wrongApp: "The download wasn't ytms."
            case .wrongVersion(let found): "The download was v\(found), not the expected version."
            case .badSignature: "The downloaded app's signature is broken."
            }
        }
    }

    static let bundleID = "com.kasvith.ytms"

    /// The release's zip for this build: each kind of Mac has its own app (release.yml), and Apple silicon's
    /// keeps the name versions before 0.0.18 update from.
    #if arch(x86_64)
    static let archive = "ytms-intel.zip"
    #else
    static let archive = "ytms.zip"
    #endif

    /// Fetches a release asset. Injected by tests; the app downloads from GitHub.
    var download: @Sendable (URL) async throws -> Data = { url in
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// Pinned to the version the user was offered, not `latest`, so a release landing mid-update can't
    /// swap in something they didn't see the notes for.
    static func assetURL(_ name: String, version: String) -> URL {
        URL(string: "https://github.com/kasvith/ytms/releases/download/v\(version)/\(name)")!
    }

    /// Replaces the app at `app` with `version`. On any failure the installed copy is left as it was.
    /// Off the main actor: hashing, unzipping and codesign take a while.
    @concurrent func install(version: String, replacing app: URL) async throws {
        let files = FileManager.default
        let folder = app.deletingLastPathComponent()
        guard files.isWritableFile(atPath: folder.path), files.isWritableFile(atPath: app.path) else {
            throw Failure.notWritable(folder.path)
        }

        async let zip = download(Self.assetURL(Self.archive, version: version))
        async let checksum = download(Self.assetURL(Self.archive + ".sha256", version: version))
        let (archiveData, checksumData) = try await (zip, checksum)
        let expected = String(bytes: checksumData, encoding: .utf8)?.split(whereSeparator: \.isWhitespace).first
        let actual = SHA256.hash(data: archiveData).map { String(format: "%02x", $0) }.joined()
        guard expected?.lowercased() == actual else { throw Failure.checksumMismatch }

        // A scratch folder on the app's own volume, so the final moves are renames, not copies.
        let staging = try files.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                    appropriateFor: app, create: true)
        defer { try? files.removeItem(at: staging) }
        let archive = staging.appending(path: "ytms.zip")
        try archiveData.write(to: archive)
        guard await Self.run("/usr/bin/ditto", "-x", "-k", archive.path, staging.path) else { throw Failure.badArchive }

        let new = staging.appending(path: "ytms.app")
        guard let info = Self.info(of: new) else { throw Failure.badArchive }
        guard info["CFBundleIdentifier"] as? String == Self.bundleID else { throw Failure.wrongApp }
        let found = info["CFBundleShortVersionString"] as? String ?? "?"
        guard found == version else { throw Failure.wrongVersion(found) }
        guard await Self.run("/usr/bin/codesign", "--verify", "--strict", new.path) else { throw Failure.badSignature }

        // Two renames (old copy aside, new one in), putting the old copy back if the second fails. Plain
        // moves rather than `replaceItemAt`, which carries the old copy's metadata onto the new one.
        let old = staging.appending(path: "old.app")
        try files.moveItem(at: app, to: old)
        do {
            try files.moveItem(at: new, to: app)
        } catch {
            try? files.moveItem(at: old, to: app)
            throw error
        }
    }

    /// Reopens `app` once this process has exited. The shell outlives ytms, waits for its pid to go, and
    /// opens the (now updated) bundle; the path is passed as `$0` so it needs no quoting.
    static func relaunchAfterExit(_ app: URL) {
        let pid = ProcessInfo.processInfo.processIdentifier
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        let script = "while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\""
        process.arguments = ["-c", script, app.path]
        try? process.run()
    }

    private static func info(of app: URL) -> [String: Any]? {
        NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist")) as? [String: Any]
    }

    /// Runs a tool to completion without blocking a thread; true when it exits 0.
    private static func run(_ tool: String, _ arguments: String...) async -> Bool {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return await withCheckedContinuation { done in
            process.terminationHandler = { done.resume(returning: $0.terminationStatus == 0) }
            do { try process.run() } catch { done.resume(returning: false) }
        }
    }
}
