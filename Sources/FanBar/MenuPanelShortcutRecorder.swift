import AppKit
import Carbon
import Combine

/// Keeps recording and its temporary event monitor in sync with shortcut registration.
@MainActor
final class MenuPanelShortcutRecorder: ObservableObject {
    typealias EventHandler = (NSEvent) -> NSEvent?
    typealias InstallMonitor = (@escaping EventHandler) -> Any?

    @Published private(set) var isRecording = false
    private let manager: MenuPanelShortcutManager
    private let notificationCenter: NotificationCenter
    private let activeWindow: () -> NSWindow?
    private let installMonitor: InstallMonitor
    private let removeMonitor: (Any) -> Void
    private weak var attachedWindow: NSWindow?
    private weak var recordingWindow: NSWindow?
    private var monitor: Any?
    private var focusObservers: [NotificationObserverToken] = []

    init(
        manager: MenuPanelShortcutManager,
        notificationCenter: NotificationCenter = .default,
        activeWindow: @escaping () -> NSWindow? = { NSApp?.keyWindow },
        installMonitor: @escaping InstallMonitor = { NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: $0) },
        removeMonitor: @escaping (Any) -> Void = { NSEvent.removeMonitor($0) }
    ) {
        self.manager = manager
        self.notificationCenter = notificationCenter
        self.activeWindow = activeWindow
        self.installMonitor = installMonitor
        self.removeMonitor = removeMonitor
    }

    func attach(window: NSWindow?) {
        attachedWindow = window
        if window == nil, isRecording {
            Task { @MainActor [weak self] in self?.cancel() }
        }
    }

    func start() {
        guard !isRecording else { return }
        manager.suspend()
        isRecording = true
        recordingWindow = attachedWindow ?? activeWindow()
        installFocusObservers()
        monitor = installMonitor { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
        if monitor == nil { cancel() }
    }

    func cancel() {
        guard isRecording else { return }
        removeActiveMonitor()
        manager.resume()
    }

    func clear() {
        removeActiveMonitor()
        manager.set(nil)
    }

    private func installFocusObservers() {
        focusObservers = [
            NotificationObserverToken(
                center: notificationCenter,
                name: NSWindow.didResignKeyNotification,
                object: recordingWindow,
                queue: nil
            ) { [weak self] _ in
                Self.cancelOnMainActor(self)
            },
            NotificationObserverToken(
                center: notificationCenter,
                name: NSApplication.didResignActiveNotification,
                object: nil,
                queue: nil
            ) { [weak self] _ in
                Self.cancelOnMainActor(self)
            },
        ]
    }

    private nonisolated static func cancelOnMainActor(_ recorder: MenuPanelShortcutRecorder?) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { recorder?.cancel() }
        } else {
            Task { @MainActor in recorder?.cancel() }
        }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        if isEventForAnotherWindow(event) {
            cancel()
            return event
        }
        if event.keyCode == UInt16(kVK_Escape) {
            cancel()
        } else if let shortcut = MenuPanelShortcut.from(event) {
            removeActiveMonitor()
            manager.set(shortcut)
        }
        return nil
    }

    private func isEventForAnotherWindow(_ event: NSEvent) -> Bool {
        guard let recordingWindow else { return false }
        if let eventWindow = event.window {
            return eventWindow !== recordingWindow
        }
        return event.windowNumber != 0 && recordingWindow.windowNumber > 0
            && event.windowNumber != recordingWindow.windowNumber
    }

    private func removeActiveMonitor() {
        if let monitor { removeMonitor(monitor) }
        monitor = nil
        focusObservers.removeAll()
        recordingWindow = nil
        isRecording = false
    }
}
