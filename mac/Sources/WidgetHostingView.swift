import AppKit
import SwiftUI

/// Makes the whole widget draggable, with an outline where it will land and a menu on right-click.
final class WidgetHostingView: NSHostingView<WidgetView> {
    var makeMenu: (() -> NSMenu)?

    private var grabPoint = CGPoint.zero
    private var neighbors: [CGRect] = []

    private lazy var outline: DesktopPanel = {
        let panel = DesktopPanel(content: NSHostingView(rootView: LandingOutline()))
        panel.ignoresMouseEvents = true
        return panel
    }()

    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }

    override func mouseDown(with event: NSEvent) {
        grabPoint = event.locationInWindow
        neighbors = AppleWidgets.frames()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window else { return }
        let mouse = NSEvent.mouseLocation
        window.setFrameOrigin(CGPoint(x: mouse.x - grabPoint.x, y: mouse.y - grabPoint.y))

        guard let area = window.screen?.visibleFrame,
              let spot = WidgetGrid.snap(window.frame, to: neighbors, in: area) else { return }
        outline.setFrameOrigin(spot)
        outline.order(.below, relativeTo: window.windowNumber)
    }

    override func mouseUp(with event: NSEvent) {
        guard outline.isVisible else { return }
        window?.setFrame(outline.frame, display: true, animate: true)
        outline.orderOut(nil)
    }
}
