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
class AppDelegate: NSObject, NSApplicationDelegate {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let popover = NSPopover()
    private let autoClicker = AutoClicker()
    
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
        
        let storyBoard = NSStoryboard(name: "Main", bundle: nil)
        guard let viewController = storyBoard.instantiateController(withIdentifier: "ViewController") as? MainViewController else { fatalError("Unable to find ViewController!") }
        viewController.stopClicking = autoClicker.stop
        viewController.cpsDisplayChanged = { [weak self] in self?.setCPSDisplay($0) }
        setCPSDisplay(UserDefaults.standard.bool(forKey: "ShowCPSInMenuBar"))
        popover.contentViewController = viewController
        popover.behavior = .transient
        
        let keyEvents: NSEvent.EventTypeMask = [.keyDown, .keyUp, .flagsChanged]
        NSEvent.addGlobalMonitorForEvents(matching: keyEvents) { [autoClicker] event in
            autoClicker.handleKeyEvent(event)
        }
        // Local presses can cancel a stale shortcut, but must never start one.
        NSEvent.addLocalMonitorForEvents(matching: keyEvents) { [autoClicker] event in
            autoClicker.handleKeyEvent(event, allowActivation: false)
            return event
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [autoClicker] _ in
            MainActor.assumeIsolated { autoClicker.stop() }
        }
        
        // Listen for clicker status changes
        NotificationCenter.default.addObserver(self, selector: #selector(clickerStatusChanged), name: .clickerStatusChanged, object: nil)
        
        // Ask for accessibillity permissions
        let checkOptPrompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as NSString
        let options = [checkOptPrompt: true]
        AXIsProcessTrustedWithOptions(options as CFDictionary?)
        
        // Show Popover for first time
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {     // Wait to prevent popover appears at wrong position
            self.togglePopOver()
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        autoClicker.stop()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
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
        guard let button = statusItem.button else { fatalError("Could not find status item button!") }
        
        if popover.isShown {
            popover.performClose(self)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
        }
    }
    
    /// Updates the menubar icon color based on clicker status
    @objc func clickerStatusChanged(notification: Notification) {
        guard let isActive = notification.userInfo?["isActive"] as? Bool else { return }
        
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
