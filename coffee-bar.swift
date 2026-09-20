import AppKit
import Foundation
import IOKit.pwr_mgt

// MARK: - Floating Screen-Bottom HUD Controller

final class CoffeeHUDController {
    static let shared = CoffeeHUDController()
    private var window: NSPanel?

    func show(
        title: String,
        subtitle: String? = nil,
        iconName: String = "cup.and.saucer.fill",
        duration: TimeInterval = 1.0,
        completion: (() -> Void)? = nil
    ) {
        DispatchQueue.main.async {
            self.window?.close()

            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 220, height: 44),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .statusBar
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]

            let visualEffect = NSVisualEffectView()
            visualEffect.material = .hudWindow
            visualEffect.blendingMode = .behindWindow
            visualEffect.state = .active
            visualEffect.wantsLayer = true
            visualEffect.layer?.cornerRadius = 22
            visualEffect.layer?.masksToBounds = true
            visualEffect.layer?.borderColor = NSColor.white.withAlphaComponent(0.2).cgColor
            visualEffect.layer?.borderWidth = 0.5

            let stack = NSStackView()
            stack.orientation = .horizontal
            stack.spacing = 10
            stack.alignment = .centerY
            stack.edgeInsets = NSEdgeInsets(top: 8, left: 16, bottom: 8, right: 18)

            // Icon
            let imageView = NSImageView()
            if let img = NSImage(systemSymbolName: iconName, accessibilityDescription: nil) {
                let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
                imageView.image = img.withSymbolConfiguration(config)
                imageView.contentTintColor = NSColor(red: 1.0, green: 0.78, blue: 0.45, alpha: 1.0)
                stack.addArrangedSubview(imageView)
            } else {
                let emoji = NSTextField(labelWithString: "☕️")
                emoji.font = NSFont.systemFont(ofSize: 18)
                stack.addArrangedSubview(emoji)
            }

            // Text Stack
            let textStack = NSStackView()
            textStack.orientation = .vertical
            textStack.spacing = 1
            textStack.alignment = .leading

            let titleLabel = NSTextField(labelWithString: title)
            titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
            titleLabel.textColor = .white
            textStack.addArrangedSubview(titleLabel)

            if let sub = subtitle, !sub.isEmpty {
                let subLabel = NSTextField(labelWithString: sub)
                subLabel.font = NSFont.systemFont(ofSize: 11, weight: .regular)
                subLabel.textColor = NSColor.white.withAlphaComponent(0.7)
                textStack.addArrangedSubview(subLabel)
            }

            stack.addArrangedSubview(textStack)

            visualEffect.addSubview(stack)
            stack.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: visualEffect.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: visualEffect.trailingAnchor),
                stack.topAnchor.constraint(equalTo: visualEffect.topAnchor),
                stack.bottomAnchor.constraint(equalTo: visualEffect.bottomAnchor)
            ])

            panel.contentView = visualEffect

            let fitting = stack.fittingSize
            let finalWidth = max(180, fitting.width)
            let finalHeight = max(44, fitting.height)

            // Position at middle bottom of the active screen
            let screen = NSScreen.main ?? NSScreen.screens.first
            let screenFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let x = screenFrame.midX - (finalWidth / 2)
            let y = screenFrame.minY + 54 // Bottom center, just above the Dock

            panel.setFrame(NSRect(x: x, y: y, width: finalWidth, height: finalHeight), display: true)
            panel.alphaValue = 0
            panel.orderFrontRegardless()

            self.window = panel

            // Quick fade-in
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.12
                panel.animator().alphaValue = 1.0
            }, completionHandler: {
                // Brief duration on screen
                DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                    // Quick fade-out
                    NSAnimationContext.runAnimationGroup({ context in
                        context.duration = 0.2
                        panel.animator().alphaValue = 0.0
                    }, completionHandler: {
                        panel.close()
                        if self.window === panel {
                            self.window = nil
                        }
                        completion?()
                    })
                }
            })
        }
    }
}

// MARK: - App Delegate for Daemon Mode

final class CoffeeAppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var assertionID: IOPMAssertionID = 0
    private var timer: Timer?
    private var startTime: Date = Date()
    private var durationSeconds: TimeInterval = 0 // 0 means indefinite
    private var stateDirURL: URL

    private var statusMenuItem: NSMenuItem?
    private var timeRemainingMenuItem: NSMenuItem?

    private var sigtermSource: DispatchSourceSignal?
    private var sigintSource: DispatchSourceSignal?

    init(durationSeconds: TimeInterval, stateDir: String?) {
        self.durationSeconds = durationSeconds

        if let stateDir = stateDir, !stateDir.isEmpty {
            self.stateDirURL = URL(fileURLWithPath: (stateDir as NSString).expandingTildeInPath)
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            self.stateDirURL = home.appendingPathComponent(".tinycast-coffee", isDirectory: true)
        }

        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as menu bar accessory (no Dock icon, no main window)
        NSApp.setActivationPolicy(.accessory)

        // Setup State Directory & PID file
        setupStateDirectory()
        writeStateFile()

        // Acquire Sleep Assertion
        acquireSleepAssertion()

        // Setup Menu Bar Status Item
        setupStatusItem()

        // Setup Signal Traps for clean termination
        setupSignalHandlers()

        // Show brief bottom-center HUD
        var subDesc = "Mac will stay awake"
        if durationSeconds > 0 {
            let m = Int(durationSeconds) / 60
            subDesc = m >= 60 ? "Active for \(m / 60)h" : "Active for \(m)m"
        }
        CoffeeHUDController.shared.show(
            title: "Coffee Active",
            subtitle: subDesc,
            iconName: "cup.and.saucer.fill",
            duration: 1.0
        )

        // Setup Timer for updates & auto-quit
        startTime = Date()
        updateMenuText()

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    // MARK: - Sleep Assertion

    private func acquireSleepAssertion() {
        let reason = "Tinycast Coffee: Keeping Mac Awake" as CFString
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )

        if result != kIOReturnSuccess {
            NSLog("Warning: Could not create display sleep assertion (code %d). Trying system sleep assertion...", result)
            let fallbackResult = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &assertionID
            )
            if fallbackResult != kIOReturnSuccess {
                NSLog("Error: Failed to create power assertion (code %d)", fallbackResult)
            }
        }
    }

    private func releaseSleepAssertion() {
        if assertionID != 0 {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
        }
    }

    // MARK: - Menu Bar Setup

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = item

        if let button = item.button {
            if let symbolImage = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "Coffee Active") {
                symbolImage.isTemplate = true
                button.image = symbolImage
            } else {
                button.title = "☕️"
            }
            button.toolTip = "Coffee is Active (Keeping Mac awake)"
        }

        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        // Header Item
        let status = NSMenuItem(title: "☕️ Coffee Active", action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        self.statusMenuItem = status

        // Time Remaining
        let timeItem = NSMenuItem(title: "Duration: Indefinite", action: nil, keyEquivalent: "")
        timeItem.isEnabled = false
        menu.addItem(timeItem)
        self.timeRemainingMenuItem = timeItem

        menu.addItem(NSMenuItem.separator())

        // Duration Presets
        let presetsHeader = NSMenuItem(title: "Change Duration:", action: nil, keyEquivalent: "")
        presetsHeader.isEnabled = false
        menu.addItem(presetsHeader)

        menu.addItem(makePresetItem(title: "Indefinitely", duration: 0))
        menu.addItem(makePresetItem(title: "15 Minutes", duration: 15 * 60))
        menu.addItem(makePresetItem(title: "30 Minutes", duration: 30 * 60))
        menu.addItem(makePresetItem(title: "1 Hour", duration: 60 * 60))
        menu.addItem(makePresetItem(title: "2 Hours", duration: 2 * 60 * 60))
        menu.addItem(makePresetItem(title: "4 Hours", duration: 4 * 60 * 60))

        menu.addItem(NSMenuItem.separator())

        // Deactivate Action
        let deactivateItem = NSMenuItem(
            title: "Deactivate Coffee",
            action: #selector(deactivateAction),
            keyEquivalent: "d"
        )
        deactivateItem.target = self
        menu.addItem(deactivateItem)

        statusItem?.menu = menu
    }

    private func makePresetItem(title: String, duration: TimeInterval) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(presetSelected(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = duration
        if durationSeconds == duration {
            item.state = .on
        } else {
            item.state = .off
        }
        return item
    }

    @objc private func presetSelected(_ sender: NSMenuItem) {
        if let duration = sender.representedObject as? TimeInterval {
            self.durationSeconds = duration
            self.startTime = Date()
            writeStateFile()
            rebuildMenu()
            updateMenuText()

            let sub = duration > 0 ? "Set for \(Int(duration) / 60)m" : "Set to Indefinite"
            CoffeeHUDController.shared.show(
                title: "Coffee Duration Updated",
                subtitle: sub,
                iconName: "cup.and.saucer.fill",
                duration: 1.0
            )
        }
    }

    @objc private func deactivateAction() {
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            self.statusItem = nil
        }
        CoffeeHUDController.shared.show(
            title: "Coffee Deactivated",
            subtitle: "Normal sleep restored",
            iconName: "cup.and.saucer",
            duration: 1.0
        ) { [weak self] in
            self?.deactivateAndExit()
        }
    }

    // MARK: - Timer & State Updates

    private func tick() {
        if durationSeconds > 0 {
            let elapsed = Date().timeIntervalSince(startTime)
            let remaining = durationSeconds - elapsed
            if remaining <= 0 {
                // Time's up!
                if let item = statusItem {
                    NSStatusBar.system.removeStatusItem(item)
                    self.statusItem = nil
                }
                CoffeeHUDController.shared.show(
                    title: "Coffee Finished",
                    subtitle: "Duration expired",
                    iconName: "cup.and.saucer",
                    duration: 1.0
                ) { [weak self] in
                    self?.deactivateAndExit()
                }
                return
            }
        }
        updateMenuText()
    }

    private func updateMenuText() {
        if durationSeconds <= 0 {
            timeRemainingMenuItem?.title = "Keeping awake indefinitely"
            statusItem?.button?.toolTip = "Coffee: Keeping Mac awake (Indefinite)"
        } else {
            let elapsed = Date().timeIntervalSince(startTime)
            let remaining = max(0, durationSeconds - elapsed)
            let minutes = Int(remaining) / 60
            let seconds = Int(remaining) % 60
            let formatted = String(format: "%02d:%02d remaining", minutes, seconds)
            timeRemainingMenuItem?.title = formatted
            statusItem?.button?.toolTip = "Coffee: Keeping Mac awake (\(formatted))"
        }
    }

    // MARK: - State & PID Files

    private func setupStateDirectory() {
        try? FileManager.default.createDirectory(at: stateDirURL, withIntermediateDirectories: true)
    }

    private func writeStateFile() {
        let pid = ProcessInfo.processInfo.processIdentifier
        let pidURL = stateDirURL.appendingPathComponent("coffee.pid")
        let jsonURL = stateDirURL.appendingPathComponent("coffee.json")

        try? "\(pid)\n".write(to: pidURL, atomically: true, encoding: .utf8)

        let stateDict: [String: Any] = [
            "pid": pid,
            "startTime": startTime.timeIntervalSince1970,
            "durationSeconds": durationSeconds,
            "isActive": true
        ]

        if let data = try? JSONSerialization.data(withJSONObject: stateDict, options: [.prettyPrinted]) {
            try? data.write(to: jsonURL)
        }
    }

    private func removeStateFiles() {
        let pidURL = stateDirURL.appendingPathComponent("coffee.pid")
        let jsonURL = stateDirURL.appendingPathComponent("coffee.json")

        try? FileManager.default.removeItem(at: pidURL)
        try? FileManager.default.removeItem(at: jsonURL)
    }

    // MARK: - Signal Handling

    private func setupSignalHandlers() {
        signal(SIGTERM, SIG_IGN)
        signal(SIGINT, SIG_IGN)

        let sigterm = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        sigterm.setEventHandler { [weak self] in
            self?.deactivateAndExit()
        }
        sigterm.resume()
        self.sigtermSource = sigterm

        let sigint = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        sigint.setEventHandler { [weak self] in
            self?.deactivateAndExit()
        }
        sigint.resume()
        self.sigintSource = sigint
    }

    // MARK: - Clean Deactivation

    private func deactivateAndExit() {
        timer?.invalidate()
        timer = nil

        releaseSleepAssertion()

        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            self.statusItem = nil
        }

        removeStateFiles()

        NSApp.terminate(nil)
    }
}

// MARK: - Standalone HUD Mode Delegate

final class HUDOnlyAppDelegate: NSObject, NSApplicationDelegate {
    let title: String
    let subtitle: String?
    let icon: String

    init(title: String, subtitle: String?, icon: String) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        CoffeeHUDController.shared.show(title: title, subtitle: subtitle, iconName: icon, duration: 1.0) {
            NSApp.terminate(nil)
        }
    }
}

// MARK: - Main Entry Point

let args = ProcessInfo.processInfo.arguments

// Check if launched purely to display a brief bottom HUD
if let hudIndex = args.firstIndex(of: "--show-hud") {
    let title = hudIndex + 1 < args.count ? args[hudIndex + 1] : "Coffee"
    let subtitle = hudIndex + 2 < args.count && !args[hudIndex + 2].hasPrefix("--") ? args[hudIndex + 2] : nil
    var icon = "cup.and.saucer.fill"
    if let iconIndex = args.firstIndex(of: "--icon"), iconIndex + 1 < args.count {
        icon = args[iconIndex + 1]
    }

    let app = NSApplication.shared
    let delegate = HUDOnlyAppDelegate(title: title, subtitle: subtitle, icon: icon)
    app.delegate = delegate
    app.run()
    exit(0)
}

var duration: TimeInterval = 0
var stateDir: String? = nil

var i = 1
while i < args.count {
    let arg = args[i]
    if arg == "--duration" && i + 1 < args.count {
        duration = TimeInterval(args[i + 1]) ?? 0
        i += 1
    } else if arg == "--duration-string" && i + 1 < args.count {
        let str = args[i + 1].lowercased().trimmingCharacters(in: .whitespaces)
        if str.hasSuffix("m") {
            let val = Double(str.dropLast()) ?? 0
            duration = val * 60
        } else if str.hasSuffix("h") {
            let val = Double(str.dropLast()) ?? 0
            duration = val * 3600
        } else if str.hasSuffix("s") {
            let val = Double(str.dropLast()) ?? 0
            duration = val
        } else {
            duration = Double(str) ?? 0
        }
        i += 1
    } else if arg == "--state-dir" && i + 1 < args.count {
        stateDir = args[i + 1]
        i += 1
    }
    i += 1
}

let app = NSApplication.shared
let delegate = CoffeeAppDelegate(durationSeconds: duration, stateDir: stateDir)
app.delegate = delegate
app.run()
