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
    private var attemptedRecovery = false
    private var unknownCount = 0

    /// An interrupted observation must not count towards either loss or recovery.
    mutating func interrupt() {
        firstLoss = nil
        verifiedSince = nil
        unknownCount = 0
    }

    mutating func observe(_ modes: [UInt8]?, count: Int, now: Date) -> Action {
        guard let modes, count > 0, modes.count == count,
              modes.allSatisfy({ $0 == 0 || $0 == 1 || $0 == 3 }) else {
            verifiedSince = nil
            firstLoss = nil
            unknownCount += 1
            return unknownCount >= 3 ? .handBack : .wait
        }
        unknownCount = 0
        if modes.allSatisfy({ $0 == 1 }) {
            firstLoss = nil
            if let verifiedSince {
                if now.timeIntervalSince(verifiedSince) >= 60 { attemptedRecovery = false }
            } else {
                verifiedSince = now
            }
            return .normal
        }
        verifiedSince = nil
        guard let firstLoss else {
            firstLoss = now
            return .wait
        }
        guard now.timeIntervalSince(firstLoss) >= 2 else { return .wait }
        self.firstLoss = nil
        guard !attemptedRecovery else { return .handBack }
        attemptedRecovery = true
        return .reapply
    }
}
