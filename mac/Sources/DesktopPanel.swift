import AppKit

/// A transparent, borderless window that lives on the desktop, the size of the widget.
final class DesktopPanel: NSPanel {
    init(content: NSView) {
        super.init(contentRect: CGRect(origin: .zero, size: Frame.size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // Just above the desktop icons, where it can take clicks, and below every app window.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        contentView = content
    }
}
