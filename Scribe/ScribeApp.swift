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

// MARK: - Tray Icon State

enum TrayIconState {
    case idle
    case listening   // recording — ear wiggle animation
    case writing     // transcribing — eye scan animation
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let state = AppState()

    // Animation
    private var animationTimer: Timer?
    private var animationFrameIndex = 0
    private var currentTrayState: TrayIconState = .idle

    private let listeningFrames = ["ListeningFrame1", "ListeningFrame2", "ListeningFrame3"]
    private let writingFrames = ["WritingFrame1", "WritingFrame2", "WritingFrame3"]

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

        setTrayIcon(state: .idle)
        button.action = #selector(togglePopover)
        button.target = self

        // Observe state changes to swap tray icon + animation.
        state.onRecordingChanged = { [weak self] recording in
            DispatchQueue.main.async {
                if recording {
                    self?.setTrayIcon(state: .listening)
                } else if self?.state.transcribing == true {
                    self?.setTrayIcon(state: .writing)
                } else {
                    self?.setTrayIcon(state: .idle)
                }
                self?.rebuildMenu()
            }
        }

        state.onTrayStateChanged = { [weak self] in
            DispatchQueue.main.async {
                if self?.state.recording == true {
                    self?.setTrayIcon(state: .listening)
                } else if self?.state.transcribing == true {
                    self?.setTrayIcon(state: .writing)
                } else {
                    self?.setTrayIcon(state: .idle)
                }
                self?.rebuildMenu()
            }
        }

        rebuildMenu()
    }

    // MARK: - Tray Icon Animation

    private func setTrayIcon(state newState: TrayIconState) {
        currentTrayState = newState
        animationTimer?.invalidate()
        animationTimer = nil
        animationFrameIndex = 0

        switch newState {
        case .idle:
            applyStaticIcon(named: "TrayIcon")

        case .listening:
            // Show first frame immediately, then animate.
            applyAnimationFrame(from: listeningFrames)
            animationTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                self?.advanceFrame()
            }

        case .writing:
            applyAnimationFrame(from: writingFrames)
            animationTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
                self?.advanceFrame()
            }
        }
    }

    private func advanceFrame() {
        let frames: [String]
        switch currentTrayState {
        case .idle: return
        case .listening: frames = listeningFrames
        case .writing: frames = writingFrames
        }

        animationFrameIndex = (animationFrameIndex + 1) % frames.count
        applyAnimationFrame(from: frames)
    }

    private func applyAnimationFrame(from frames: [String]) {
        guard animationFrameIndex < frames.count else { return }
        applyStaticIcon(named: frames[animationFrameIndex])
    }

    private func applyStaticIcon(named imageName: String) {
        guard let button = statusItem.button else { return }
        if let img = NSImage(named: imageName) {
            img.isTemplate = true
            img.size = NSSize(width: 22, height: 22)
            button.image = img
        } else {
            // Fallback: SF Symbol
            button.image = NSImage(
                systemSymbolName: "waveform",
                accessibilityDescription: "Whisker"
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
        } else if state.transcribing {
            let item = NSMenuItem(title: "Transcribing...", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        } else {
            let start = NSMenuItem(title: "Start Recording", action: #selector(startRecording), keyEquivalent: "")
            start.target = self
            start.isEnabled = state.serverOnline
            menu.addItem(start)
        }

        menu.addItem(.separator())

        let toggle = NSMenuItem(title: "Show Whisker", action: #selector(togglePopover), keyEquivalent: "")
        toggle.target = self
        menu.addItem(toggle)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit Whisker", action: #selector(quitApp), keyEquivalent: "q")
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
}
