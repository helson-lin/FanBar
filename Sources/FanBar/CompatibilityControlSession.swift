import Foundation

/// Only the initial probe and an approved safety release may open a connection.
/// In particular, a readback after a release must never start another helper.
@MainActor
final class CompatibilityControlSession: CompatibilityControlClient {
    private let client: any FanControlClient
    private let knownFanCount: () -> Int
    private let isApproved: () -> Bool
    private var initialProbe = true
    private(set) var expectedCount = 0

    init(client: any FanControlClient, knownFanCount: @escaping () -> Int, isApproved: @escaping () -> Bool) {
        self.client = client
        self.knownFanCount = knownFanCount
        self.isApproved = isApproved
    }

    func fans() async throws -> [FanReading] {
        let mayConnect = initialProbe && isApproved()
        initialProbe = false
        let readings = try await client.fans(allowReconnect: mayConnect)
        // A local refresh can discover another fan while the helper is replying.
        expectedCount = max(expectedCount, knownFanCount(), readings.count)
        guard readings.count == expectedCount else {
            throw HelperClientError(message: UnconfirmedHandBack.Issue.unconfirmed.title.text)
        }
        return readings
    }

    func setAllFans(rpm: Int) async throws {
        guard isApproved() else { throw CancellationError() }
        try await client.setAllFans(rpm: rpm, allowReconnect: false)
    }

    func setCoolingFraction(_ fraction: Float) async throws {
        guard isApproved() else { throw CancellationError() }
        try await client.setCoolingFraction(fraction, allowReconnect: false)
    }

    func restoreAutomatic() async throws {
        if isApproved() {
            try await client.restoreAutomatic()
        } else {
            try await client.restoreAutomaticIfConnected()
        }
    }

    static func confirmsAutomatic(_ readings: [FanReading], expectedCount: Int) -> Bool {
        !readings.isEmpty && readings.count >= expectedCount
            && Set(readings.map(\.index)) == Set(0..<readings.count)
            && readings.allSatisfy { !$0.isManual }
    }
}
