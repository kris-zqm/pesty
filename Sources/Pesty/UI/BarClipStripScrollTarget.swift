import AppKit
import SwiftUI

/// Marks the card strip's viewport for the panel without intercepting card clicks.
struct BarClipStripScrollTarget: NSViewRepresentable {
    func makeNSView(context: Context) -> TrackingView { TrackingView() }
    func updateNSView(_ nsView: TrackingView, context: Context) {}

    final class TrackingView: NSView {
        private static let pointsPerCard: CGFloat = 40
        private static let unphasedScrollInterval: TimeInterval = 0.25

        private var selectsOnPreciseScroll: Bool?
        private var scrollRemainder: CGFloat = 0
        private var lastScrollTime: TimeInterval = -.infinity

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            (window as? BarPanel)?.clipStripScrollTarget = self
        }

        func handleScrollWheel(_ event: NSEvent) -> Bool {
            let x = event.scrollingDeltaX
            let y = event.scrollingDeltaY
            let overStrip = bounds.intersection(visibleRect)
                .contains(convert(event.locationInWindow, from: nil))

            if !event.momentumPhase.isEmpty {
                return selectsOnPreciseScroll == true
            }

            if !event.hasPreciseScrollingDeltas {
                guard overStrip, x != 0 || y != 0 else { return false }
                let delta = abs(x) > abs(y) ? x : y
                ClipboardStore.shared.moveSelection(by: delta < 0 ? 1 : -1)
                return true
            }

            // Lock the axis for smooth gestures so horizontal swipes can stay native.
            let phase = event.phase
            if phase == .mayBegin || phase == .began
                || (phase.isEmpty && event.timestamp - lastScrollTime > Self.unphasedScrollInterval) {
                selectsOnPreciseScroll = nil
                scrollRemainder = 0
            }
            lastScrollTime = event.timestamp

            if phase.isEmpty || selectsOnPreciseScroll == nil, x != 0 || y != 0 {
                selectsOnPreciseScroll = overStrip && abs(y) > abs(x)
            }
            guard selectsOnPreciseScroll == true else {
                scrollRemainder = 0
                return false
            }

            // Discard a partial step when the user reverses direction.
            if scrollRemainder * y < 0 { scrollRemainder = 0 }
            scrollRemainder += y
            let steps = Int(scrollRemainder / Self.pointsPerCard)
            if steps != 0 {
                scrollRemainder -= CGFloat(steps) * Self.pointsPerCard
                ClipboardStore.shared.moveSelection(by: -steps)
            }
            return true
        }
    }
}
