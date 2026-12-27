import AppKit

/// Finds the widgets that macOS shows on the desktop. There is no API for that, so this
/// looks for Notification Center windows that are the size of a widget.
enum AppleWidgets {
    /// Each window is this much larger than the visible widget on every side.
    private static let windowPadding: CGFloat = 8
    private static let sizes = [1, 2, 4].map(WidgetGrid.span)

    /// The visible widgets, in AppKit's bottom-left coordinates.
    static func frames() -> [CGRect] {
        let owners = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui")
            .map { Int($0.processIdentifier) }
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        let top = NSScreen.screens.first?.frame.maxY ?? 0

        return windows.compactMap { window in
            guard let owner = window[kCGWindowOwnerPID as String] as? Int, owners.contains(owner),
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds)?.insetBy(dx: windowPadding, dy: windowPadding),
                  sizes.contains(frame.width), sizes.contains(frame.height) else { return nil }
            return CGRect(x: frame.minX, y: top - frame.maxY, width: frame.width, height: frame.height)
        }
    }
}
