import Combine
import SwiftUI

/// Fires on schedule however often the parent redraws. A publisher stored as a plain property of a
/// view starts over with every redraw, and the 2-second refresh would keep a slower one from firing.
private struct RepeatingTimer: ViewModifier {
    @State private var publisher: Publishers.Autoconnect<Timer.TimerPublisher>
    private let perform: (Date) -> Void

    init(interval: TimeInterval, perform: @escaping (Date) -> Void) {
        _publisher = State(initialValue: Timer.publish(every: interval, on: .main, in: .common).autoconnect())
        self.perform = perform
    }

    func body(content: Content) -> some View {
        content.onReceive(publisher, perform: perform)
    }
}

extension View {
    func onTimer(every interval: TimeInterval, perform: @escaping (Date) -> Void) -> some View {
        modifier(RepeatingTimer(interval: interval, perform: perform))
    }
}
