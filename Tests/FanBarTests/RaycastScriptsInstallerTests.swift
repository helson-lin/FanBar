import Darwin
import XCTest
@testable import FanBar

@MainActor
final class RaycastScriptsInstallerTests: XCTestCase {
    // XCTest makes a fresh instance per test, so `root` can be a constant. It
    // and the helpers below are nonisolated because the setUp/tearDown
    // overrides are; they touch no main-actor state.
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private nonisolated var source: URL { root.appendingPathComponent("Bundle/Raycast") }
    private nonisolated var destination: URL { root.appendingPathComponent("Support/Raycast") }
    private var pasted: [String] = []
    private var opened = 0

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        for name in ["fanbar-auto.sh", "fanbar-preset.sh"] {
            try writeScript(name, "echo \(name)")
        }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private nonisolated func writeScript(_ name: String, _ body: String) throws {
        let url = source.appendingPathComponent(name)
        try "#!/bin/bash\n\(body)\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
    }

    private func makeInstaller(sourceURL: URL? = nil, raycast: Bool = true) -> RaycastScriptsInstaller {
        RaycastScriptsInstaller(
            sourceURL: sourceURL ?? source,
            destinationURL: destination,
            isRaycastInstalled: { raycast },
            copyToPasteboard: { [weak self] in self?.pasted.append($0) },
            openRaycast: { [weak self] in self?.opened += 1 }
        )
    }

    func testStatesBeforeSetUp() {
        XCTAssertEqual(makeInstaller(sourceURL: root.appendingPathComponent("missing")).state, .unavailable)
        XCTAssertEqual(makeInstaller(raycast: false).state, .raycastMissing)
        XCTAssertEqual(makeInstaller().state, .ready)
    }

    func testSetUpCopiesExecutableScriptsCopiesThePathAndOpensRaycast() {
        let original = source.appendingPathComponent("fanbar-auto.sh")
        XCTAssertEqual(setxattr(original.path, "com.apple.quarantine", "0081;0;FanBar;", 15, 0, 0), 0)
        let installer = makeInstaller()

        installer.setUp()

        XCTAssertEqual(installer.state, .copied)
        XCTAssertNil(installer.failure)
        XCTAssertEqual(pasted, [destination.path])
        XCTAssertEqual(opened, 1)
        for name in ["fanbar-auto.sh", "fanbar-preset.sh"] {
            let copy = destination.appendingPathComponent(name)
            XCTAssertTrue(FileManager.default.isExecutableFile(atPath: copy.path), name)
        }
        let copy = destination.appendingPathComponent("fanbar-auto.sh")
        XCTAssertEqual(getxattr(copy.path, "com.apple.quarantine", nil, 0, 0, 0), -1, "quarantine must not travel")
    }

    func testLaunchSyncWaitsForTheFirstSetUp() {
        makeInstaller().syncIfSetUp()
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
    }

    func testLaunchSyncUpdatesScriptsAndDropsRetiredOnesOnly() throws {
        makeInstaller().setUp()
        let mine = destination.appendingPathComponent("my-own-script.sh")
        try "#!/bin/bash\n".write(to: mine, atomically: true, encoding: .utf8)
        // A newer app: one script changed, one retired.
        try writeScript("fanbar-auto.sh", "echo updated")
        try FileManager.default.removeItem(at: source.appendingPathComponent("fanbar-preset.sh"))

        makeInstaller().syncIfSetUp()

        let auto = try String(contentsOf: destination.appendingPathComponent("fanbar-auto.sh"), encoding: .utf8)
        XCTAssertTrue(auto.contains("echo updated"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.appendingPathComponent("fanbar-preset.sh").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: mine.path), "files FanBar did not ship stay")
    }

    private func destinationText(_ name: String) throws -> String {
        try String(contentsOf: destination.appendingPathComponent(name), encoding: .utf8)
    }

    func testLaunchSyncKeepsAScriptTheUserEdited() throws {
        makeInstaller().setUp()
        let edited = destination.appendingPathComponent("fanbar-preset.sh")
        try "#!/bin/bash\necho my presets\n".write(to: edited, atomically: true, encoding: .utf8)
        // A newer app changes both scripts.
        try writeScript("fanbar-preset.sh", "echo new preset")
        try writeScript("fanbar-auto.sh", "echo new auto")

        makeInstaller().syncIfSetUp()

        XCTAssertTrue(try destinationText("fanbar-preset.sh").contains("echo my presets"), "the user's edit survives")
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo new auto"), "untouched scripts still update")

        // And once the user's edit is unchanged, later syncs still leave it alone.
        try writeScript("fanbar-preset.sh", "echo newer preset")
        makeInstaller().syncIfSetUp()
        XCTAssertTrue(try destinationText("fanbar-preset.sh").contains("echo my presets"))
    }

    /// A file size limit cuts long writes short, as a full disk does.
    private func syncWithWriteLimit(_ limit: rlim_t = 4_096) {
        var saved = rlimit()
        XCTAssertEqual(getrlimit(RLIMIT_FSIZE, &saved), 0)
        let previousHandler = signal(SIGXFSZ, SIG_IGN)
        defer {
            XCTAssertEqual(setrlimit(RLIMIT_FSIZE, &saved), 0)
            signal(SIGXFSZ, previousHandler)
        }
        var limited = saved
        limited.rlim_cur = limit
        XCTAssertEqual(setrlimit(RLIMIT_FSIZE, &limited), 0)
        makeInstaller().syncIfSetUp()
    }

    private static let longBody = "echo updated\n" + String(repeating: "# padding\n", count: 1_000)

    func testFailedUpdateLeavesTheOldScriptWorkingAndRetriesAtTheNextLaunch() throws {
        makeInstaller().setUp()
        try writeScript("fanbar-auto.sh", Self.longBody)
        syncWithWriteLimit()

        let copy = destination.appendingPathComponent("fanbar-auto.sh")
        XCTAssertEqual(try destinationText("fanbar-auto.sh"), "#!/bin/bash\necho fanbar-auto.sh\n")
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: copy.path))

        makeInstaller().syncIfSetUp()
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo updated"), "not mistaken for a user's edit")
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: copy.path))
    }

    func testScriptUpdatedBeforeAFailureStillFollowsTheNextVersion() throws {
        makeInstaller().setUp()
        try writeScript("fanbar-auto.sh", "echo second")
        try writeScript("fanbar-preset.sh", Self.longBody)
        syncWithWriteLimit()
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo second"))

        try writeScript("fanbar-auto.sh", "echo third")
        makeInstaller().syncIfSetUp()
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo third"), "not mistaken for a user's edit")
        XCTAssertTrue(try destinationText("fanbar-preset.sh").contains("echo updated"))
    }

    func testManifestWriteFailureDoesNotStrandScriptsOnAnOlderVersion() throws {
        makeInstaller().setUp()
        try writeScript("fanbar-auto.sh", "echo second")
        try writeScript("fanbar-preset.sh", Self.longBody)
        // Small enough to reject both the manifest and the long script while a short script would fit.
        syncWithWriteLimit(100)

        try writeScript("fanbar-auto.sh", "echo third")
        makeInstaller().syncIfSetUp()
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo third"), "v1 -> partial v2 -> v3 still updates")
        XCTAssertTrue(try destinationText("fanbar-preset.sh").contains("echo updated"))
    }

    func testPendingManifestDigestsKeepOwnershipAcrossFailedReconcile() throws {
        makeInstaller().setUp()
        let v1Auto = try Data(contentsOf: destination.appendingPathComponent("fanbar-auto.sh"))
        let v2Auto = Data("#!/bin/bash\necho second\n".utf8)
        let manifestURL = destination.appendingPathComponent(RaycastScriptsInstaller.manifestName)
        let pending: [String: [String]] = [
            "fanbar-auto.sh": [RaycastScriptsInstaller.digest(v1Auto), RaycastScriptsInstaller.digest(v2Auto)],
        ]
        try JSONEncoder().encode(pending).write(to: manifestURL, options: .atomic)
        try v2Auto.write(to: destination.appendingPathComponent("fanbar-auto.sh"), options: .atomic)

        try writeScript("fanbar-auto.sh", "echo third")
        makeInstaller().syncIfSetUp()

        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo third"))
        let reconciled = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: manifestURL))
        XCTAssertEqual(reconciled["fanbar-auto.sh"], RaycastScriptsInstaller.digest(Data("#!/bin/bash\necho third\n".utf8)))
    }

    func testUnreadableManifestPreservesOriginalRecordAndRetriesUpgrade() throws {
        makeInstaller().setUp()
        let manifestURL = destination.appendingPathComponent(RaycastScriptsInstaller.manifestName)
        try writeScript("fanbar-auto.sh", "echo second")
        // Only the manifest is unreadable while the folder remains writable; a regression
        // that falls back to an empty manifest would overwrite it and strand fanbar-auto.sh.
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: manifestURL.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: manifestURL.path) }

        makeInstaller().syncIfSetUp()
        XCTAssertEqual(try destinationText("fanbar-auto.sh"), "#!/bin/bash\necho fanbar-auto.sh\n")

        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: manifestURL.path)
        makeInstaller().syncIfSetUp()
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo second"), "original manifest stays intact for retry")
    }

    func testBrokenSymlinkManifestStopsWithoutReplacingIt() throws {
        makeInstaller().setUp()
        let manifestURL = destination.appendingPathComponent(RaycastScriptsInstaller.manifestName)
        let missingTarget = root.appendingPathComponent("Unmounted/manifest.json").path
        try FileManager.default.removeItem(at: manifestURL)
        try FileManager.default.createSymbolicLink(atPath: manifestURL.path, withDestinationPath: missingTarget)
        try writeScript("fanbar-auto.sh", "echo second")

        makeInstaller().syncIfSetUp()

        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: manifestURL.path), missingTarget)
        XCTAssertEqual(try destinationText("fanbar-auto.sh"), "#!/bin/bash\necho fanbar-auto.sh\n")
    }

    func testCorruptManifestStopsWithoutOverwritingManifestOrScripts() throws {
        makeInstaller().setUp()
        let manifestURL = destination.appendingPathComponent(RaycastScriptsInstaller.manifestName)
        let corrupt = Data("{bad".utf8)
        try corrupt.write(to: manifestURL, options: .atomic)
        try writeScript("fanbar-auto.sh", "echo second")

        makeInstaller().syncIfSetUp()

        XCTAssertEqual(try Data(contentsOf: manifestURL), corrupt)
        XCTAssertEqual(try destinationText("fanbar-auto.sh"), "#!/bin/bash\necho fanbar-auto.sh\n")
    }

    func testAScriptThatCannotBeReadIsLeftAlone() throws {
        makeInstaller().setUp()
        let locked = destination.appendingPathComponent("fanbar-auto.sh")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
        let link = destination.appendingPathComponent("fanbar-preset.sh")
        let unmounted = root.appendingPathComponent("Unmounted/fanbar-preset.sh").path
        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: unmounted)
        try writeScript("fanbar-auto.sh", "echo new auto")

        makeInstaller().syncIfSetUp()

        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), unmounted)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo fanbar-auto.sh"))

        // Readable again and never edited, so it is still FanBar's to update.
        makeInstaller().syncIfSetUp()
        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo new auto"))
    }

    func testRetiringAScriptKeepsTheUsersEditedCopy() throws {
        makeInstaller().setUp()
        let edited = destination.appendingPathComponent("fanbar-preset.sh")
        try "#!/bin/bash\necho mine\n".write(to: edited, atomically: true, encoding: .utf8)
        try FileManager.default.removeItem(at: source.appendingPathComponent("fanbar-preset.sh"))

        makeInstaller().syncIfSetUp()

        XCTAssertTrue(FileManager.default.fileExists(atPath: edited.path))
    }

    func testDeletingAnEditedCopyBringsBackTheStockScript() throws {
        makeInstaller().setUp()
        let edited = destination.appendingPathComponent("fanbar-preset.sh")
        try "#!/bin/bash\necho mine\n".write(to: edited, atomically: true, encoding: .utf8)
        makeInstaller().syncIfSetUp()
        try FileManager.default.removeItem(at: edited)

        makeInstaller().syncIfSetUp()

        XCTAssertTrue(try destinationText("fanbar-preset.sh").contains("echo fanbar-preset.sh"))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: edited.path))
    }

    func testFilesWrittenBeforeTheManifestAreJudgedByContent() throws {
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        // Identical to the bundle: adopted. Different: treated as the user's.
        try FileManager.default.copyItem(
            at: source.appendingPathComponent("fanbar-auto.sh"),
            to: destination.appendingPathComponent("fanbar-auto.sh")
        )
        try "#!/bin/bash\necho someone else\n".write(
            to: destination.appendingPathComponent("fanbar-preset.sh"), atomically: true, encoding: .utf8
        )

        makeInstaller().setUp()
        try writeScript("fanbar-auto.sh", "echo updated auto")
        makeInstaller().syncIfSetUp()

        XCTAssertTrue(try destinationText("fanbar-auto.sh").contains("echo updated auto"))
        XCTAssertTrue(try destinationText("fanbar-preset.sh").contains("echo someone else"))
    }

    func testBundledScriptsMatchTheRepository() throws {
        // package-app.sh copies integrations/raycast as-is; keep the two lists in step.
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let scripts = try FileManager.default.contentsOfDirectory(
            atPath: repository.appendingPathComponent("integrations/raycast").path
        ).filter { $0.hasSuffix(".sh") }
        XCTAssertEqual(scripts.count, 4)
        XCTAssertTrue(scripts.allSatisfy { $0.hasPrefix("fanbar-") }, "launch sync only manages fanbar-*.sh")
    }
}
