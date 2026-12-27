//! The outline that shows where the widget will land. It's drawn without a web page,
//! because a second one takes more than 100 MB of memory.
//!
//! These functions must run on the main thread, like Tauri's setup and its commands that aren't async.

const WIDTH: f64 = 344.0;
const HEIGHT: f64 = 164.0;
const RADIUS: f64 = 27.0;
const LINE: f64 = 2.0;
const OPACITY: f64 = 0.8;

#[cfg(target_os = "linux")]
pub use linux::{create, hide, show};
#[cfg(target_os = "macos")]
pub use macos::{create, hide, show};

#[cfg(target_os = "linux")]
mod linux {
    use super::{HEIGHT, LINE, OPACITY, RADIUS, WIDTH};
    use gtk::{DrawingArea, Window, WindowType, cairo, prelude::*};
    use std::{cell::OnceCell, f64::consts::FRAC_PI_2};
    use tauri::WebviewWindow;

    thread_local! {
        static OUTLINE: OnceCell<(Window, DrawingArea)> = const { OnceCell::new() };
    }

    /// Call this before the widget shows, so that the outline ends up under it. The window is
    /// always there and lets clicks through. Only its drawing comes and goes.
    pub fn create() {
        let window = Window::new(WindowType::Toplevel);
        window.set_title("Homelab Stats outline");
        window.set_size_request(WIDTH as i32, HEIGHT as i32);
        window.set_resizable(false);
        window.set_decorated(false);
        window.set_accept_focus(false);
        window.set_skip_taskbar_hint(true);
        window.set_skip_pager_hint(true);
        window.set_keep_below(true);
        window.stick();
        window.set_app_paintable(true);
        window.set_visual(WidgetExt::screen(&window).and_then(|screen| screen.rgba_visual()).as_ref());

        let drawing = DrawingArea::new();
        drawing.connect_draw(|_, context| {
            let _ = draw(context);
            false.into()
        });
        window.add(&drawing);
        window.realize();
        window.input_shape_combine_region(Some(&cairo::Region::create()));
        window.show();
        OUTLINE.with(|outline| outline.set((window, drawing)).ok());
    }

    pub fn show(_widget: &WebviewWindow, x: f64, y: f64) {
        OUTLINE.with(|outline| {
            if let Some((window, drawing)) = outline.get() {
                window.move_(x.round() as i32, y.round() as i32);
                drawing.show();
            }
        });
    }

    pub fn hide() {
        OUTLINE.with(|outline| {
            if let Some((_, drawing)) = outline.get() {
                drawing.hide();
            }
        });
    }

    fn draw(context: &cairo::Context) -> Result<(), cairo::Error> {
        let inset = LINE / 2.0;
        let radius = RADIUS - inset;
        let (left, top, right, bottom) = (RADIUS, RADIUS, WIDTH - RADIUS, HEIGHT - RADIUS);
        for (corner, (x, y)) in [(right, top), (right, bottom), (left, bottom), (left, top)].into_iter().enumerate() {
            let start = (corner as f64 - 1.0) * FRAC_PI_2;
            context.arc(x, y, radius, start, start + FRAC_PI_2);
        }
        context.close_path();
        context.set_source_rgba(1.0, 1.0, 1.0, OPACITY);
        context.set_line_width(LINE);
        context.stroke()
    }
}

#[cfg(target_os = "macos")]
mod macos {
    use super::{HEIGHT, LINE, OPACITY, RADIUS, WIDTH};
    use crate::desktop;
    use objc2::{MainThreadMarker, MainThreadOnly, rc::Retained};
    use objc2_app_kit::{
        NSBackingStoreType, NSColor, NSScreen, NSWindow, NSWindowOrderingMode, NSWindowStyleMask,
    };
    use objc2_foundation::{NSPoint, NSRect, NSSize};
    use std::cell::OnceCell;
    use tauri::WebviewWindow;

    thread_local! {
        static OUTLINE: OnceCell<Retained<NSWindow>> = const { OnceCell::new() };
    }

    pub fn create() {
        let Some(main_thread) = MainThreadMarker::new() else { return };
        // SAFETY: the window isn't released when it closes, so `OUTLINE` stays valid.
        let window = unsafe {
            let window = NSWindow::initWithContentRect_styleMask_backing_defer(
                NSWindow::alloc(main_thread),
                NSRect::new(NSPoint::ZERO, NSSize::new(WIDTH, HEIGHT)),
                NSWindowStyleMask::Borderless,
                NSBackingStoreType::Buffered,
                false,
            );
            window.setReleasedWhenClosed(false);
            window
        };
        window.setOpaque(false);
        window.setBackgroundColor(Some(&NSColor::clearColor()));
        window.setHasShadow(false);
        window.setIgnoresMouseEvents(true);
        desktop::place_above_icons(&window);

        if let Some(view) = window.contentView() {
            view.setWantsLayer(true);
            if let Some(layer) = view.layer() {
                layer.setCornerRadius(RADIUS);
                layer.setBorderWidth(LINE);
                layer.setBorderColor(Some(&NSColor::colorWithWhite_alpha(1.0, OPACITY).CGColor()));
            }
        }
        OUTLINE.with(|outline| outline.set(window).ok());
    }

    pub fn show(widget: &WebviewWindow, x: f64, y: f64) {
        let (Some(main_thread), Ok(widget)) = (MainThreadMarker::new(), widget.ns_window()) else { return };
        // SAFETY: Tauri returns the window's NSWindow, and this is the main thread.
        let widget: &NSWindow = unsafe { &*widget.cast() };
        // AppKit measures from the bottom of the main screen, which is the first one.
        let Some(screen) = NSScreen::screens(main_thread).firstObject() else { return };
        let bottom = screen.frame().size.height - y - HEIGHT;
        OUTLINE.with(|outline| {
            if let Some(window) = outline.get() {
                window.setFrameOrigin(NSPoint::new(x, bottom));
                window.orderWindow_relativeTo(NSWindowOrderingMode::Below, widget.windowNumber());
            }
        });
    }

    pub fn hide() {
        OUTLINE.with(|outline| {
            if let Some(window) = outline.get() {
                window.orderOut(None);
            }
        });
    }
}
