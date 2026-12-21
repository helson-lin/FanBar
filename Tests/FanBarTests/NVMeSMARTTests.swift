import XCTest

final class NVMeSMARTTests: XCTestCase {
    func testExclusiveClientCanReopenAfterSuccessfulAndFailedSamples() throws {
        // Isolate the fake IOKit factory in its own executable so it cannot
        // intercept hardware queries in other tests or the application.
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let binary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: binary) }
        let compiler = Process()
        compiler.currentDirectoryURL = root
        compiler.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        compiler.arguments = [
            "clang", "-Wall", "-Werror", "-I", "Sources/AppleSMC/include", "Tests/AppleSMCTests/NVMeSMART.c",
            "-framework", "IOKit", "-framework", "CoreFoundation", "-o", binary.path,
        ]
        try compiler.run()
        compiler.waitUntilExit()
        guard compiler.terminationStatus == 0 else { return XCTFail("Could not build the fake NVMe client") }
        let probe = Process()
        probe.executableURL = binary
        try probe.run()
        probe.waitUntilExit()
        XCTAssertEqual(probe.terminationStatus, 0)
    }
}
