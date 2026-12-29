import AppKit
import CryptoKit
import Darwin
import FanBarShared
import Foundation

/// Hands the bundled Raycast Script Commands to Raycast with as few steps as
/// Raycast allows. Raycast has no way for another app to add a script
/// directory, so FanBar copies the scripts to a stable folder, puts that path
/// on the clipboard and opens Raycast; the user adds the folder once.
///
/// The folder lives outside the bundle so it survives app updates, and is
/// refreshed from the bundle at every launch once set up, so scripts update
/// with the app.
@MainActor
final class RaycastScriptsInstaller: ObservableObject {
    enum State: Equatable {
        /// This build has no bundled scripts (e.g. `swift run`).
        case unavailable
        case raycastMissing
        case ready
        /// Scripts were copied; Raycast still needs the folder once.
        case copied
    }

    static let shared = RaycastScriptsInstaller()
    nonisolated static let raycastBundleID = "com.raycast.macos"
    nonisolated static let downloadURL = URL(string: "https://www.raycast.com")!

    @Published private(set) var state: State = .unavailable
    @Published private var failureText: (() -> String)?
    var failure: String? { failureText?() }

    let destinationURL: URL
    private let sourceURL: URL?
    private let isRaycastInstalled: () -> Bool
    private let copyToPasteboard: (String) -> Void
    private let openRaycast: () -> Void

    init(
        sourceURL: URL? = Bundle.main.resourceURL?.appendingPathComponent("Raycast", isDirectory: true),
        destinationURL: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/FanBar/Raycast", isDirectory: true),
        isRaycastInstalled: @escaping () -> Bool = {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: RaycastScriptsInstaller.raycastBundleID) != nil
        },
        copyToPasteboard: @escaping (String) -> Void = { text in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        },
        openRaycast: @escaping () -> Void = {
            guard let url = NSWorkspace.shared.urlForApplication(
                withBundleIdentifier: RaycastScriptsInstaller.raycastBundleID
            ) else { return }
            NSWorkspace.shared.open(url)
        }
    ) {
        self.sourceURL = sourceURL
        self.destinationURL = destinationURL
        self.isRaycastInstalled = isRaycastInstalled
        self.copyToPasteboard = copyToPasteboard
        self.openRaycast = openRaycast
        refresh()
    }

    private var bundledScripts: [URL] {
        guard let sourceURL else { return [] }
        return ((try? FileManager.default.contentsOfDirectory(at: sourceURL, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "sh" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func refresh() {
        if bundledScripts.isEmpty {
            state = .unavailable
        } else if !isRaycastInstalled() {
            state = .raycastMissing
        } else {
            state = FileManager.default.fileExists(atPath: destinationURL.path) ? .copied : .ready
        }
    }

    /// Copies the scripts, puts the folder path on the clipboard, opens Raycast.
    func setUp() {
        failureText = nil
        do {
            try copyScripts()
        } catch {
            let detail = error.localizedDescription
            failureText = {
                fanBarFormat(
                    "无法准备 Raycast 脚本：%@",
                    "Could not prepare the Raycast scripts: %@",
                    detail
                )
            }
            refresh()
            return
        }
        copyToPasteboard(destinationURL.path)
        openRaycast()
        refresh()
    }

    /// At launch: once the user has set up Raycast, keep the copy in step with
    /// this app version. Does nothing before the first setup.
    func syncIfSetUp() {
        guard FileManager.default.fileExists(atPath: destinationURL.path), !bundledScripts.isEmpty else { return }
        try? copyScripts()
    }

    func revealInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([destinationURL])
    }

    /// Name of the record of what FanBar last wrote, kept beside the scripts.
    nonisolated static let manifestName = ".fanbar-scripts.json"

    /// Writes the bundled scripts, but never over a user's edits: a script
    /// whose contents differ from what FanBar last wrote there belongs to the
    /// user now, and stays until they delete it. Retired scripts go only if
    /// unedited, and files FanBar never wrote are not touched at all.
    private func copyScripts() throws {
        let manager = FileManager.default
        try manager.createDirectory(at: destinationURL, withIntermediateDirectories: true)
        let manifestURL = destinationURL.appendingPathComponent(Self.manifestName)
        let written = try Self.loadManifest(from: manifestURL, fileManager: manager)
        let plans = try bundledScripts.map { script in
            let contents = try Data(contentsOf: script)
            return PlannedScript(
                name: script.lastPathComponent,
                target: destinationURL.appendingPathComponent(script.lastPathComponent),
                contents: contents,
                digest: Self.digest(contents)
            )
        }
        var pending = written
        var finalManifest = written
        var updates: [PlannedScript] = []
        for plan in plans {
            switch ownership(of: plan, written: written, fileManager: manager) {
            case .managed:
                updates.append(plan)
                pending[plan.name, default: []].insert(plan.digest)
            case .userEdited:
                finalManifest[plan.name] = nil
            case .unreadable:
                break
            }
        }
        // Record previous and intended digests before replacing any script so a
        // partial write or failed final manifest write never strands a managed script.
        if pending != written || !manager.fileExists(atPath: manifestURL.path) {
            try Self.saveManifest(pending, to: manifestURL)
        }
        let update = Result {
            try applyScriptUpdates(updates, bundledNames: Set(plans.map(\.name)), written: written, manifest: &finalManifest)
        }
        switch update {
        case .success:
            try Self.saveManifest(finalManifest, to: manifestURL)
        case .failure(let error):
            try? Self.saveManifest(finalManifest, to: manifestURL)
            throw error
        }
    }

    private func ownership(
        of plan: PlannedScript,
        written: [String: Set<String>],
        fileManager: FileManager
    ) -> ScriptOwnership {
        if let current = try? Data(contentsOf: plan.target) {
            let currentDigest = Self.digest(current)
            let known = written[plan.name] ?? []
            // Unknown to the manifest yet identical, or matches a recorded digest: ours.
            return (currentDigest == plan.digest || known.contains(currentDigest)) ? .managed : .userEdited
        }
        if (try? fileManager.attributesOfItem(atPath: plan.target.path)) != nil {
            // Something is there but cannot be read, such as a link to an unmounted disk.
            return .unreadable
        }
        return .managed
    }

    private func applyScriptUpdates(
        _ updates: [PlannedScript],
        bundledNames: Set<String>,
        written: [String: Set<String>],
        manifest: inout [String: Set<String>]
    ) throws {
        let manager = FileManager.default
        for plan in updates {
            // Atomic: a half-written script would pass for the user's edit and never be repaired.
            try plan.contents.write(to: plan.target, options: .atomic)
            manifest[plan.name] = [plan.digest]
            try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: plan.target.path)
            // A downloaded app's files can carry quarantine; Raycast runs these directly.
            removexattr(plan.target.path, "com.apple.quarantine", 0)
        }

        // Scripts dropped from a newer build must not linger as dead commands.
        for (name, digests) in written where !bundledNames.contains(name) {
            let target = destinationURL.appendingPathComponent(name)
            if let current = try? Data(contentsOf: target), digests.contains(Self.digest(current)) {
                try manager.removeItem(at: target)
            }
            manifest[name] = nil
        }
    }

    private static func loadManifest(from url: URL, fileManager: FileManager) throws -> [String: Set<String>] {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            if isMissingFileError(error), (try? fileManager.attributesOfItem(atPath: url.path)) == nil {
                return [:]
            }
            throw error
        }
        return try JSONDecoder().decode([String: RaycastScriptsManifestEntry].self, from: data).mapValues(\.digests)
    }

    private static func saveManifest(_ manifest: [String: Set<String>], to url: URL) throws {
        let entries = manifest.mapValues(RaycastScriptsManifestEntry.init)
        try JSONEncoder().encode(entries).write(to: url, options: .atomic)
    }

    private static func isMissingFileError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return (nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileReadNoSuchFileError)
            || (nsError.domain == NSPOSIXErrorDomain && nsError.code == Int(ENOENT))
    }

    nonisolated static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

private struct PlannedScript {
    let name: String
    let target: URL
    let contents: Data
    let digest: String
}

private enum ScriptOwnership {
    case managed
    case userEdited
    case unreadable
}

private struct RaycastScriptsManifestEntry: Codable, Equatable {
    let digests: Set<String>

    init(_ digests: Set<String>) {
        self.digests = digests
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let single = try? container.decode(String.self) {
            digests = [single]
        } else {
            digests = Set(try container.decode([String].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        let sorted = digests.sorted()
        if sorted.count == 1, let only = sorted.first {
            try container.encode(only)
        } else {
            try container.encode(sorted)
        }
    }
}
