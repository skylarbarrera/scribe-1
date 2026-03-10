import Cocoa
import SwiftUI

@main
struct ScribeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Empty scene — the app lives entirely in the menu bar.
        Settings { EmptyView() }
    }
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let state = AppState()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon (belt + suspenders with Info.plist LSUIElement).
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        setupPopover()
        setupGlobalShortcut()
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }

        updateTrayIcon(recording: false)
        button.action = #selector(togglePopover)
        button.target = self

        // Observe recording state to swap tray icon.
        state.onRecordingChanged = { [weak self] recording in
            DispatchQueue.main.async {
                self?.updateTrayIcon(recording: recording)
                self?.rebuildMenu()
            }
        }

        rebuildMenu()
    }

    private func updateTrayIcon(recording: Bool) {
        guard let button = statusItem.button else { return }
        let imageName = recording ? "TrayIconRecording" : "TrayIcon"
        if let img = NSImage(named: imageName) {
            img.isTemplate = true
            img.size = NSSize(width: 18, height: 18)
            button.image = img
        } else {
            // Fallback: SF Symbol
            button.image = NSImage(
                systemSymbolName: recording ? "record.circle.fill" : "waveform",
                accessibilityDescription: "Scribe"
            )
        }
    }

    // MARK: - Context Menu

    private func rebuildMenu() {
        let menu = NSMenu()

        if state.recording {
            let stop = NSMenuItem(title: "Stop Recording", action: #selector(stopRecording), keyEquivalent: "")
            stop.target = self
            menu.addItem(stop)
        } else {
            let start = NSMenuItem(title: "Start Recording", action: #selector(startRecording), keyEquivalent: "")
            start.target = self
            start.isEnabled = state.serverOnline
            menu.addItem(start)
        }

        menu.addItem(.separator())

        let toggle = NSMenuItem(title: "Show Scribe", action: #selector(togglePopover), keyEquivalent: "")
        toggle.target = self
        menu.addItem(toggle)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit Scribe", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = nil // Use left-click for popover
    }

    // MARK: - Popover

    private func setupPopover() {
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 480)
        popover.behavior = .transient
        popover.animates = true

        let hostingController = NSHostingController(rootView: PopoverView().environment(state))
        popover.contentViewController = hostingController

        // Frosted glass: set the popover's backing to vibrancy.
        if let frameView = popover.contentViewController?.view.superview {
            let vibrancy = NSVisualEffectView(frame: frameView.bounds)
            vibrancy.autoresizingMask = [.width, .height]
            vibrancy.material = .popover
            vibrancy.blendingMode = .behindWindow
            vibrancy.state = .active
            frameView.addSubview(vibrancy, positioned: .below, relativeTo: nil)
        }
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            // Clear any assigned menu so left-click triggers popover.
            statusItem.menu = nil
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: - Recording Actions

    @objc private func startRecording() {
        Task {
            await state.startRecording()
        }
    }

    @objc private func stopRecording() {
        Task {
            await state.stopRecording()
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - Global Shortcut (Cmd+Shift+S)

    private func setupGlobalShortcut() {
        NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.modifierFlags.contains([.command, .shift]) && event.charactersIgnoringModifiers == "s" {
                self?.togglePopover()
            }
        }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.modifierFlags.contains([.command, .shift]) && event.charactersIgnoringModifiers == "s" {
                self?.togglePopover()
                return nil
            }
            return event
        }
    }

    // Right-click shows the menu.
    func statusItemRightClick() {
        rebuildMenu()
        statusItem.menu = statusItem.menu // triggers display
        statusItem.button?.performClick(nil)
    }
}
