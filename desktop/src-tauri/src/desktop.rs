//! Puts the widget on the desktop, below the other apps, and finds Apple's widgets there.

use serde::Serialize;

/// In logical pixels from the top left of the main screen, like the positions in the web page.
#[derive(Serialize)]
pub struct Frame {
    x: f64,
    y: f64,
    width: f64,
    height: f64,
}

#[cfg(not(target_os = "macos"))]
pub fn settle(window: &tauri::WebviewWindow) -> tauri::Result<()> {
    window.set_always_on_bottom(true)
}

#[cfg(not(target_os = "macos"))]
pub fn apple_widgets() -> Vec<Frame> {
    Vec::new()
}

#[cfg(target_os = "macos")]
pub use macos::{apple_widgets, place_above_icons, settle};

#[cfg(target_os = "macos")]
mod macos {
    use super::Frame;
    use objc2_app_kit::{NSRunningApplication, NSWindow, NSWindowCollectionBehavior};
    use objc2_core_foundation::{CFDictionary, CFNumber, CFRetained, CFString, CFType, CGRect};
    use objc2_core_graphics::{
        CGRectMakeWithDictionaryRepresentation, CGWindowLevelForKey, CGWindowLevelKey, CGWindowListCopyWindowInfo,
        CGWindowListOption, kCGNullWindowID, kCGWindowBounds, kCGWindowOwnerPID,
    };
    use objc2_foundation::ns_string;
    use tauri::WebviewWindow;

    const CORNER_RADIUS: f64 = 27.0;

    pub fn settle(window: &WebviewWindow) -> tauri::Result<()> {
        let widget = window.clone();
        window.run_on_main_thread(move || {
            let Ok(pointer) = widget.ns_window() else { return };
            // SAFETY: Tauri returns the window's NSWindow, and this is the main thread.
            let window: &NSWindow = unsafe { &*pointer.cast() };

            place_above_icons(window);

            // Glass draws a dark line around its shape, which Apple's widgets don't have.
            if let Some(view) = window.contentView() {
                view.setWantsLayer(true);
                if let Some(layer) = view.layer() {
                    layer.setCornerRadius(CORNER_RADIUS);
                    layer.setMasksToBounds(true);
                }
            }
        })
    }

    /// Just above the desktop icons, where it can take clicks, and below every app window.
    pub fn place_above_icons(window: &NSWindow) {
        let icons = CGWindowLevelForKey(CGWindowLevelKey::DesktopIconWindowLevelKey);
        window.setLevel(icons as isize + 1);
        window.setCollectionBehavior(
            NSWindowCollectionBehavior::CanJoinAllSpaces
                | NSWindowCollectionBehavior::Stationary
                | NSWindowCollectionBehavior::IgnoresCycle,
        );
    }

    /// There is no API for Apple's widgets, so this looks for Notification Center windows
    /// that are the size of a widget.
    pub fn apple_widgets() -> Vec<Frame> {
        let owners: Vec<i32> = NSRunningApplication::runningApplicationsWithBundleIdentifier(ns_string!(
            "com.apple.notificationcenterui"
        ))
        .iter()
        .map(|app| app.processIdentifier())
        .collect();
        let Some(windows) = CGWindowListCopyWindowInfo(CGWindowListOption::OptionOnScreenOnly, kCGNullWindowID) else {
            return Vec::new();
        };
        // SAFETY: the list holds one dictionary with string keys for each window.
        let windows: CFRetained<objc2_core_foundation::CFArray<CFDictionary<CFString, CFType>>> =
            unsafe { CFRetained::cast_unchecked(windows) };
        windows.iter().filter_map(|window| widget_frame(&window, &owners)).collect()
    }

    fn widget_frame(window: &CFDictionary<CFString, CFType>, owners: &[i32]) -> Option<Frame> {
        /// Each window is this much larger than the visible widget on every side.
        const PADDING: f64 = 8.0;
        /// The sides of small, medium and large widgets.
        const SIDES: [f64; 3] = [164.0, 344.0, 704.0];

        // SAFETY: these are constants of the system.
        let (owner_key, bounds_key) = unsafe { (kCGWindowOwnerPID, kCGWindowBounds) };
        let owner = window.get(owner_key)?.downcast::<CFNumber>().ok()?.as_i32()?;
        if !owners.contains(&owner) {
            return None;
        }
        let bounds = window.get(bounds_key)?.downcast::<CFDictionary>().ok()?;
        let mut rect = CGRect::default();
        // SAFETY: `rect` is valid for the call to fill in.
        if !unsafe { CGRectMakeWithDictionaryRepresentation(Some(&bounds), &mut rect) } {
            return None;
        }
        let frame = Frame {
            x: rect.origin.x + PADDING,
            y: rect.origin.y + PADDING,
            width: rect.size.width - 2.0 * PADDING,
            height: rect.size.height - 2.0 * PADDING,
        };
        (SIDES.contains(&frame.width) && SIDES.contains(&frame.height)).then_some(frame)
    }
}
