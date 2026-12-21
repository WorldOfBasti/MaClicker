//
//  AppDelegate.swift
//  MaClicker
//
//  Created by Bastian Aunkofer on 07.11.21.
//  Github: https://github.com/WorldOfBasti
//

import Cocoa

@main
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let popover = NSPopover()
    private lazy var viewController = NSStoryboard(name: "Main", bundle: nil)
        .instantiateController(withIdentifier: "ViewController") as! MainViewController
    private let autoClicker = AutoClicker()
    private let keyEvents: NSEvent.EventTypeMask = [.keyDown, .keyUp, .flagsChanged]
    private var globalMonitor: Any?
    private var setupPanel: ClickSetupPanel?
    private var accessTimer: Timer?
    
    func applicationDidFinishLaunching(_ aNotification: Notification) {
        // Set default UserDefaults
        UserDefaults.standard.register(defaults: [
            "ClicksPerSecond": 10,
            "ShowCPSInMenuBar": false,
            "LimitEnabled" : false,
            "ClickLimit": 100
        ])
        ClickSpeed.normalize()
        
        // Set up menubar icon
        let icon = NSImage(named: "MenubarIcon")
        icon?.size = NSSize(width: 16, height: 16)
        icon?.isTemplate = true
        statusItem.button?.image = icon
        statusItem.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopOver)
        
        viewController.stopClicking = autoClicker.stop
        viewController.cpsDisplayChanged = { [weak self] in self?.setCPSDisplay($0) }
        viewController.accessButton.target = self
        viewController.accessButton.action = #selector(showClickSetup)
        setCPSDisplay(UserDefaults.standard.bool(forKey: "ShowCPSInMenuBar"))
        popover.contentViewController = viewController
        popover.behavior = .transient
        
        // Local presses can cancel a stale shortcut, but must never start one.
        NSEvent.addLocalMonitorForEvents(matching: keyEvents) { [autoClicker] event in
            autoClicker.handleKeyEvent(event, allowActivation: false)
            return event
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [autoClicker] _ in
            MainActor.assumeIsolated { autoClicker.stop() }
        }
        // Access can be granted after the user dismisses setup.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didDeactivateApplicationNotification, object: nil, queue: .main) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard app?.bundleIdentifier == "com.apple.systempreferences" else { return }
            MainActor.assumeIsolated { self?.refreshAccess() }
        }
        
        // Listen for clicker status changes
        NotificationCenter.default.addObserver(self, selector: #selector(clickerStatusChanged), name: .clickerStatusChanged, object: nil)
        
        refreshAccess()
        if viewController.access == .missing {
            showClickSetup()
        } else {
            // Wait for the menu bar item to reach its final position.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if !self.popover.isShown && self.setupPanel == nil { self.showPopover() }
            }
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        accessTimer?.invalidate()
        autoClicker.stop()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }

    private func refreshAccess() {
        let access = ClickAccess.current
        if access != viewController.access {
            autoClicker.stop()
            if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
            globalMonitor = nil
            viewController.access = access
            if let setupPanel {
                setupPanel.close()
                showPopover()
            }
        }
        if access != .missing && globalMonitor == nil {
            globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: keyEvents) { [weak self] event in
                guard let self, self.setupPanel == nil else { return }
                self.autoClicker.handleKeyEvent(event)
            }
        }
    }

    @objc private func showClickSetup() {
        guard setupPanel == nil, let setup = ClickSetup(access: viewController.access) else { return }
        autoClicker.stop()
        popover.performClose(self)
        let panel = ClickSetupPanel(setup: setup)
        setupPanel = panel
        panel.delegate = self
        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        panel.makeKeyAndOrderFront(nil)
        updateAccessTimer()
    }

    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === setupPanel else { return }
        setupPanel = nil
        updateAccessTimer()
    }

    // While clicking, losing the global shortcut can also take away the user's stop key.
    private func updateAccessTimer() {
        accessTimer?.invalidate()
        accessTimer = nil
        if setupPanel != nil || autoClicker.isActive {
            accessTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshAccess() }
            }
        }
    }

    private func setCPSDisplay(_ enabled: Bool) {
        if enabled {
            autoClicker.onCPSUpdate = { [weak self] in self?.displayCPS($0) }
        } else {
            autoClicker.onCPSUpdate = nil
            displayCPS(nil)
        }
    }

    private func displayCPS(_ cps: Double?) {
        let title = cps.map { String.localizedStringWithFormat("%.2f", $0) } ?? ""
        guard let button = statusItem.button, button.title != title else { return }
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        button.title = title
    }

    /// Show/hide popover
    @objc func togglePopOver() {
        if popover.isShown {
            popover.performClose(self)
        } else {
            setupPanel?.close()
            refreshAccess()
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
    }
    
    /// Updates the menubar icon color based on clicker status
    @objc func clickerStatusChanged(notification: Notification) {
        guard let isActive = notification.userInfo?["isActive"] as? Bool else { return }
        updateAccessTimer()
        
        DispatchQueue.main.async {
            if isActive {
                // Create a green filled version of the icon
                if let originalIcon = NSImage(named: "MenubarIcon") {
                    let greenIcon = self.createTintedImage(from: originalIcon, tintColor: .systemGreen)
                    greenIcon.size = NSSize(width: 16, height: 16)
                    self.statusItem.button?.image = greenIcon
                }
            } else {
                // Reset to default template icon
                let icon = NSImage(named: "MenubarIcon")
                icon?.size = NSSize(width: 16, height: 16)
                icon?.isTemplate = true
                self.statusItem.button?.image = icon
            }
        }
    }
    
    /// Creates a tinted version of an image
    private func createTintedImage(from image: NSImage, tintColor: NSColor) -> NSImage {
        let tintedImage = NSImage(size: image.size)
        tintedImage.lockFocus()
        
        tintColor.set()
        
        let imageRect = NSRect(origin: .zero, size: image.size)
        image.draw(in: imageRect, from: imageRect, operation: .sourceOver, fraction: 1.0)
        imageRect.fill(using: .sourceAtop)
        
        tintedImage.unlockFocus()
        return tintedImage
    }
}
