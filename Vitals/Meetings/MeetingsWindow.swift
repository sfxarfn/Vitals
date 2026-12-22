import AppKit
import SwiftUI

/// The Meetings window. AppKit owns it rather than a SwiftUI `Window` scene,
/// which can open itself at launch or on state restoration — Vitals starts
/// silent, and this opens only when asked for.
///
/// Like Settings, it makes Vitals a regular app while it is up. The two share
/// that policy, so whichever closes last puts the accessory one back.
@MainActor
enum MeetingsWindow {
    private static var window: NSWindow?
    private static var closeObserver: NSObjectProtocol?
    private static let calendar = MeetingCalendar()

    static var isOpen: Bool { window != nil }

    static func open() {
        if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        NSApp.activate()
        if window == nil { make() }
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
        Task { await calendar.open() }
    }

    private static func make() {
        let new = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 880, height: 620),
                           styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                           backing: .buffered, defer: false)
        new.title = "Meetings"
        new.titleVisibility = .hidden
        new.titlebarAppearsTransparent = true
        new.isReleasedWhenClosed = false
        new.contentMinSize = NSSize(width: 700, height: 480)
        let host = NSHostingView(rootView: MeetingsView(calendar: calendar, store: .shared))
        // The window sets the size; left alone the host would resize it to fit.
        host.sizingOptions = []
        new.contentView = host
        new.center()
        new.setFrameAutosaveName("Meetings")
        calendar.show(.now)
        window = new
        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: new, queue: .main
        ) { _ in
            MainActor.assumeIsolated { closed() }
        }
    }

    private static func closed() {
        MeetingStore.shared.flushNotes()
        calendar.close()
        window = nil
        if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        closeObserver = nil
        // Deferred a turn for the same reason as Settings: let it finish closing.
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard window == nil, !SettingsWindow.isOpen else { return }
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }
}
