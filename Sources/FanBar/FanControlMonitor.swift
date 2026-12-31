import Foundation

/// A separate read-only capability. Local RPM readings alone cannot identify
/// the controller, including when a curve legitimately requests 0 RPM.
protocol FanModeReading {
    func fanModes(count: Int) -> [UInt8]?
}

enum FanModeReadback {
    /// Match the helper's key order. Only a missing key permits trying a
    /// different representation. A transient failure is not a zero mode.
    static func modes(count: Int, read: (String) throws -> [UInt8]) -> [UInt8]? {
        guard (1...8).contains(count) else { return nil }
        for suffix in ["md", "Md"] {
            let first: [UInt8]
            do {
                first = try read("F0" + suffix)
            } catch SMCError.unsupportedKey(_, 0x10084) {
                continue
            } catch {
                return nil
            }
            guard first.count == 1 else { return nil }
            var result = first
            for index in 1..<count {
                guard let bytes = try? read("F\(index)" + suffix), bytes.count == 1 else { return nil }
                result.append(contentsOf: bytes)
            }
            return result
        }
        guard let bytes = try? read("FS! "), (1...2).contains(bytes.count) else { return nil }
        let mask = bytes.reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        return (0..<count).map { UInt8((mask >> $0) & 1) }
    }
}

/// One corrective write per loss episode. Acceptance of that write does
/// not rearm the monitor. Only sustained manual readback can do that.
struct FanControlMonitor {
    enum Action { case normal, wait, reapply, handBack }
    private var firstLoss: Date?
    private var verifiedSince: Date?
    private var unverifiedSince: Date?
    private var attemptedRecovery = false
    private var waitingForFreshPair = false
    private var lastSample: Date?

    /// An interrupted observation clears evidence, never the retry budget.
    mutating func interrupt() {
        clearLossEvidence()
        verifiedSince = nil
        lastSample = nil
    }

    /// A healthy sample or successful curve edit starts a new observation
    /// window without granting another corrective write.
    mutating func clearLossEvidence() {
        firstLoss = nil
        unverifiedSince = nil
        waitingForFreshPair = false
    }

    /// One discarded target may be replaced by a fresh pair. Another discard
    /// without verification must not extend uncertainty indefinitely.
    mutating func discardUnsentRecovery(at now: Date) -> Action {
        guard !waitingForFreshPair else { return .handBack }
        attemptedRecovery = false
        waitingForFreshPair = true
        unverifiedSince = now
        return .wait
    }

    mutating func observe(_ modes: [UInt8]?, count: Int, now: Date) -> Action {
        if let lastSample {
            let gap = now.timeIntervalSince(lastSample)
            if gap < 0 { interrupt() }
            if gap > 8 {
                // A long gap cannot confirm a loss or rearm a retry. It still
                // counts towards the time spent without verified control.
                firstLoss = nil
                verifiedSince = nil
            }
        }
        lastSample = now
        guard let modes, count > 0, modes.count == count,
              modes.allSatisfy({ $0 == 0 || $0 == 1 || $0 == 3 }) else {
            firstLoss = nil
            return waitForVerification(now)
        }
        if modes.allSatisfy({ $0 == 1 }) {
            clearLossEvidence()
            if let verifiedSince {
                if now.timeIntervalSince(verifiedSince) >= 60 { attemptedRecovery = false }
            } else {
                verifiedSince = now
            }
            return .normal
        }
        if let firstLoss, now.timeIntervalSince(firstLoss) >= 2 {
            self.firstLoss = nil
            unverifiedSince = nil
            guard !attemptedRecovery else { return .handBack }
            attemptedRecovery = true
            return .reapply
        }
        if firstLoss == nil { firstLoss = now }
        return waitForVerification(now)
    }

    /// Mixed incomplete and nonmanual samples must not freeze a curve indefinitely.
    private mutating func waitForVerification(_ now: Date) -> Action {
        verifiedSince = nil
        if let unverifiedSince {
            return now.timeIntervalSince(unverifiedSince) >= 4 ? .handBack : .wait
        }
        unverifiedSince = now
        return .wait
    }
}
