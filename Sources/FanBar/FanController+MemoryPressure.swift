import FanBarShared
import Foundation
import UserNotifications

struct SystemUsageReaders {
    let readUsage: () -> SystemUsage
    let readMemoryPressureUsage: (SystemUsage, MemoryPressureLevel, Date) -> SystemUsage

    static func make(customReadUsage: (() -> SystemUsage)?) -> Self {
        if let customReadUsage {
            return Self(
                readUsage: customReadUsage,
                readMemoryPressureUsage: { existing, kernelLevel, _ in
                    var merged = existing
                    let fresh = customReadUsage()
                    merged.memory = SystemUsageReader.applyingKernelPressureFloor(kernelLevel, to: fresh.memory)
                    merged.disks = fresh.disks
                    return merged
                }
            )
        }
        let usageReader = SystemUsageReader()
        return Self(
            readUsage: { usageReader.sample() },
            readMemoryPressureUsage: { existing, kernelLevel, now in
                usageReader.sampleMemoryAndDisks(
                    mergingInto: existing,
                    kernelPressureFloor: kernelLevel,
                    now: now
                )
            }
        )
    }
}

extension FanController {
    private static let bannerTopMemoryRefreshInterval: TimeInterval = 4

    func setMemoryPressureAlertSensitivity(_ sensitivity: MemoryPressureAlertSensitivity) {
        guard sensitivity != memoryPressureAlertSensitivity else { return }
        memoryPressureAlertSensitivity = sensitivity
        UserDefaults.standard.set(sensitivity.rawValue, forKey: MemoryPressureAlertSettings.sensitivityKey)
        memoryPressureAlertMonitor.sensitivity = sensitivity
        evaluateMemoryPressure(using: usage)
    }

    /// Choosing a system sound plays it, mirroring `setHighTemperatureAlertSound`.
    func setMemoryPressureAlertSound(_ sound: ThermalAlertSound) {
        memoryPressureAlertSound = sound
        if let storedValue = sound.storedValue {
            UserDefaults.standard.set(storedValue, forKey: MemoryPressureAlertSettings.soundKey)
        } else {
            UserDefaults.standard.removeObject(forKey: MemoryPressureAlertSettings.soundKey)
        }
        previewMemoryPressureAlertSound()
    }

    func previewMemoryPressureAlertSound() {
        if let name = memoryPressureAlertSound.systemSoundName {
            ThermalAlertSoundPlayer.play(name)
        }
    }

    func setMemoryPressureNotificationsEnabled(_ enabled: Bool) {
        memoryPressureNotificationRequestID += 1
        memoryPressureDeliveryGeneration += 1
        let requestID = memoryPressureNotificationRequestID

        guard enabled else {
            memoryPressureNotificationsEnabled = false
            isRequestingMemoryAlertPermission = false
            memoryPressureAlertMonitor.reset()
            UserDefaults.standard.set(false, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
            return
        }

        isRequestingMemoryAlertPermission = true
        guard let notificationCenter else {
            isRequestingMemoryAlertPermission = false
            memoryPressureNotificationsEnabled = false
            return
        }
        notificationCenter.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            Task { @MainActor [weak self] in
                guard let self, requestID == self.memoryPressureNotificationRequestID else { return }
                self.isRequestingMemoryAlertPermission = false

                guard granted else {
                    self.memoryPressureNotificationsEnabled = false
                    UserDefaults.standard.set(false, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
                    self.setNotificationPermissionDeniedMessage()
                    return
                }

                self.memoryPressureNotificationsEnabled = true
                self.memoryPressureDeliveryGeneration += 1
                self.memoryPressureAlertMonitor.reset()
                self.memoryPressureAlertSoundGate.reset()
                UserDefaults.standard.set(true, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
                self.evaluateMemoryPressure(using: self.usage)
            }
        }
    }

    /// Combines hand-back and memory-pressure actions so registering one never wipes the other.
    func registerNotificationCategories(sessionDuration: AutomaticRestoreDuration? = nil) {
        guard let notificationCenter else { return }
        let duration = sessionDuration ?? automaticRestoreDuration
        let categories = HandBackNotification.categories(sessionDuration: duration)
            .union(MemoryPressureAlertSettings.categories())
        notificationCenter.setNotificationCategories(categories)
    }

    func handleKernelMemoryPressureEvent(_ kernelLevel: MemoryPressureLevel, at now: Date = Date()) {
        let latest = readMemoryPressureUsage(usage, kernelLevel, now)
        setUsage(latest)
        evaluateMemoryPressure(using: latest, at: now)
    }

    func evaluateMemoryPressure(using sample: SystemUsage, at now: Date = Date()) {
        let assessment = MemoryPressureAssessment.assess(usage: sample)
        let critical = assessment?.isCritical == true ? assessment : nil
        criticalMemoryPressureAlert = critical
        if critical == nil {
            memoryBannerTopAppGeneration += 1
            topMemoryAppForBanner = nil
            lastMemoryBannerTopAppRefresh = nil
        } else {
            refreshBannerTopMemoryAppIfNeeded(force: false, now: now)
        }

        guard memoryPressureNotificationsEnabled,
              !isRequestingMemoryAlertPermission else {
            memoryPressureDeliveryGeneration += 1
            memoryPressureAlertMonitor.reset()
            return
        }

        guard let triggered = memoryPressureAlertMonitor.evaluate(assessment: assessment, at: now) else {
            return
        }
        deliverMemoryPressureNotification(for: triggered, at: now)
    }

    func resetMemoryPressureMonitorForSleep() {
        memoryPressureDeliveryGeneration += 1
        memoryPressureAlertMonitor.reset()
    }

    static func shouldRefreshBannerTopMemoryApp(
        force: Bool,
        lastRefresh: Date?,
        now: Date
    ) -> Bool {
        guard !force, let lastRefresh else { return true }
        let elapsed = now.timeIntervalSince(lastRefresh)
        return elapsed < 0 || elapsed >= bannerTopMemoryRefreshInterval
    }

    func refreshBannerTopMemoryAppIfNeeded(force: Bool, now: Date = Date()) {
        guard isPanelVisible, criticalMemoryPressureAlert != nil, Self.shouldRefreshBannerTopMemoryApp(
            force: force,
            lastRefresh: lastMemoryBannerTopAppRefresh,
            now: now
        ) else { return }
        lastMemoryBannerTopAppRefresh = now
        memoryBannerTopAppGeneration += 1
        let generation = memoryBannerTopAppGeneration
        let reader = readTopMemoryApps
        topAppsQueue.async { [weak self] in
            let apps = reader()
            Task { @MainActor [weak self] in
                guard let self,
                      self.memoryBannerTopAppGeneration == generation,
                      self.criticalMemoryPressureAlert != nil else { return }
                self.topMemoryAppForBanner = apps.first
            }
        }
    }

    func handleMemoryPressureNotificationResponse(action: String, topAppPath: String?) {
        switch action {
        case MemoryPressureAlertSettings.openActivityMonitorAction:
            onOpenActivityMonitor()
        case MemoryPressureAlertSettings.revealTopAppAction:
            if let topAppPath {
                onRevealInFinder(topAppPath)
            } else {
                onOpenActivityMonitor()
            }
        default:
            showPanel?()
        }
    }

    private func deliverMemoryPressureNotification(for assessment: MemoryPressureAssessment, at now: Date) {
        let generation = memoryPressureDeliveryGeneration
        let reader = readTopMemoryApps
        topAppsQueue.async { [weak self] in
            let topApps = reader()
            Task { @MainActor [weak self] in
                self?.postMemoryPressureNotification(
                    for: assessment,
                    topApps: topApps,
                    at: now,
                    deliveryGeneration: generation
                )
            }
        }
    }

    private func shouldPostMemoryPressureNotification(
        for assessment: MemoryPressureAssessment,
        deliveryGeneration: Int
    ) -> Bool {
        guard deliveryGeneration == memoryPressureDeliveryGeneration,
              memoryPressureNotificationsEnabled,
              !isRequestingMemoryAlertPermission else {
            return false
        }
        return assessment.severity == .critical || memoryPressureAlertSensitivity == .warningAndCritical
    }

    private func postMemoryPressureNotification(
        for assessment: MemoryPressureAssessment,
        topApps: [TopMemoryApp],
        at now: Date,
        deliveryGeneration: Int
    ) {
        guard shouldPostMemoryPressureNotification(
            for: assessment,
            deliveryGeneration: deliveryGeneration
        ) else { return }
        if let first = topApps.first, criticalMemoryPressureAlert != nil {
            topMemoryAppForBanner = first
        }
        guard let notificationCenter else { return }
        let content = MemoryPressureAlertCopy.notificationContent(for: assessment, topApps: topApps)
        let sound = memoryPressureAlertSound
        if sound != .silent, memoryPressureAlertSoundGate.allowsSound(at: now) {
            content.sound = sound.deliver(playing: ThermalAlertSoundPlayer.play)
        }
        registerNotificationCategories()
        let request = UNNotificationRequest(
            identifier: "\(MemoryPressureAlertSettings.notificationIdentifierPrefix).\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        notificationCenter.add(request) { error in
            if let error {
                NSLog("FanBar memory-pressure notification failed: %@", error.localizedDescription)
            }
        }
    }
}
