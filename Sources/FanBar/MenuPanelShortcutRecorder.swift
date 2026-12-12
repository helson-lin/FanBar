import AppKit
import Combine

/// Keeps recording and its temporary event monitor in sync with shortcut registration.
@MainActor
final class MenuPanelShortcutRecorder: ObservableObject {
    typealias EventHandler = (NSEvent) -> NSEvent?
    typealias InstallMonitor = (@escaping EventHandler) -> Any?

    @Published private(set) var isRecording = false
    private let manager: MenuPanelShortcutManager
    private let installMonitor: InstallMonitor
    private let removeMonitor: (Any) -> Void
    private var monitor: Any?

    init(
        manager: MenuPanelShortcutManager,
        installMonitor: @escaping InstallMonitor = { NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: $0) },
        removeMonitor: @escaping (Any) -> Void = { NSEvent.removeMonitor($0) }
    ) {
        self.manager = manager
        self.installMonitor = installMonitor
        self.removeMonitor = removeMonitor
    }

    func start() {
        guard !isRecording else { return }
        manager.suspend()
        isRecording = true
        monitor = installMonitor { [weak self] event in
            self?.handle(event)
            return nil
        }
        if monitor == nil { cancel() }
    }

    func cancel() {
        guard isRecording else { return }
        removeActiveMonitor()
        manager.resume()
    }

    private func handle(_ event: NSEvent) {
        if event.keyCode == 53 {
            cancel()
        } else if let shortcut = MenuPanelShortcut.from(event) {
            removeActiveMonitor()
            manager.set(shortcut)
        }
    }

    private func removeActiveMonitor() {
        if let monitor { removeMonitor(monitor) }
        monitor = nil
        isRecording = false
    }
}
