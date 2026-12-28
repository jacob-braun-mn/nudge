// nudge - a tiny menu bar break reminder for macOS.
//
// Uses only Apple's frameworks. It contains no networking code, reads and
// writes no files, and requests no macOS permissions.
//
// This file is the menu and the popup. The timing rules are in Schedule.swift.

import AppKit

enum Config {
    static let intervalMinutes = 25.0
    static let breakSeconds = 25
    static let resumeHour = 8  // "Pause until tomorrow" ends at this hour
    static let moves = [
        "Slowly turn your head left, then right.",
        "Roll your shoulders back five times.",
        "Squeeze your shoulder blades together, then relax.",
        "Look at something far away and drop your shoulders.",
        "Stand up, or sit differently than you were.",
    ]
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let statusLine = NSMenuItem(title: "Starting", action: nil, keyEquivalent: "")
    private var schedule = Schedule(interval: Config.intervalMinutes * 60,
                                    breakSeconds: Config.breakSeconds,
                                    resumeHour: Config.resumeHour,
                                    moveCount: Config.moves.count)
    private var panel: NSPanel?
    private var countdownLabel: NSTextField?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        schedule.restart(now: Date())
        render()

        // Start a fresh countdown after the display sleeps, since you were away.
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(displaySlept),
                           name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(displayWoke),
                           name: NSWorkspace.screensDidWakeNotification, object: nil)

        let timer = Timer(timeInterval: 1, target: self, selector: #selector(tick),
                          userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: Menu

    private func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🧘"

        let menu = NSMenu()
        menu.addItem(statusLine)
        menu.addItem(.separator())
        addItem("Take a break now", #selector(startBreak), to: menu)
        addItem("Pause 30 minutes", #selector(pauseForMinutes(_:)), to: menu).tag = 30
        addItem("Pause 1 hour", #selector(pauseForMinutes(_:)), to: menu).tag = 60
        addItem("Pause until tomorrow", #selector(pauseUntilTomorrow), to: menu)
        addItem("Resume / restart countdown", #selector(resume), to: menu)
        menu.addItem(.separator())
        addItem("Quit", #selector(quit), to: menu)
        statusItem.menu = menu
    }

    @discardableResult
    private func addItem(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    // MARK: Actions. Each one updates the schedule, then redraws.

    @objc private func tick() { schedule.tick(now: Date()); render() }
    @objc private func startBreak() { schedule.startBreak(); render() }
    @objc private func endBreak() { schedule.endBreak(now: Date()); render() }
    @objc private func resume() { schedule.resume(now: Date()); render() }
    @objc private func displaySlept() { schedule.displaySlept(); render() }
    @objc private func displayWoke() { schedule.displayWoke(now: Date()); render() }
    @objc private func pauseUntilTomorrow() { schedule.pauseUntilTomorrow(now: Date()); render() }

    @objc private func pauseForMinutes(_ sender: NSMenuItem) {
        schedule.pause(minutes: sender.tag, now: Date())
        render()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: Display

    private func render() {
        if let until = schedule.pausedUntil {
            let time = DateFormatter.localizedString(from: until, dateStyle: .none, timeStyle: .short)
            statusLine.title = "Paused until \(time)"
            statusItem.button?.title = "⏸"
        } else {
            statusLine.title = "Next break in \(schedule.minutesLeft(now: Date())) min"
            statusItem.button?.title = "🧘"
        }

        if let remaining = schedule.breakRemaining {
            if panel == nil { openPanel() }
            countdownLabel?.stringValue = "\(remaining)s"
        } else {
            closePanel()
        }
    }

    private func openPanel() {
        let message = NSTextField(wrappingLabelWithString: Config.moves[schedule.moveIndex])
        message.font = .systemFont(ofSize: 20, weight: .medium)
        message.alignment = .center
        message.preferredMaxLayoutWidth = 360

        let countdown = NSTextField(labelWithString: "\(Config.breakSeconds)s")
        countdown.font = .monospacedDigitSystemFont(ofSize: 16, weight: .regular)
        countdownLabel = countdown

        let skip = NSButton(title: "Skip", target: self, action: #selector(endBreak))

        let stack = NSStackView(views: [message, countdown, skip])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)

        let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 180),
                             styleMask: [.titled, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.title = "Time to move"
        window.contentView = stack
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.setContentSize(NSSize(width: 420, height: 180))
        window.center()
        window.orderFrontRegardless()  // appears without stealing keyboard focus
        panel = window
    }

    private func closePanel() {
        panel?.close()
        panel = nil
        countdownLabel = nil
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)  // menu bar only, no Dock icon
app.run()
