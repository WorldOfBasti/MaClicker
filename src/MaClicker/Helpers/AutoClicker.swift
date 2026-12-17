//
//  AutoClicker.swift
//  MaClicker
//
//  Created by Bastian Aunkofer on 13.09.24.
//  Github: https://github.com/WorldOfBasti
//

import AppKit

enum ClickSpeed {
    static let range = 1...100

    @discardableResult
    static func normalize(_ value: Int? = nil, in defaults: UserDefaults = .standard) -> Int {
        let saved = defaults.integer(forKey: "ClicksPerSecond")
        let speed = min(range.upperBound, max(range.lowerBound, value ?? saved))
        if speed != saved { defaults.set(speed, forKey: "ClicksPerSecond") }
        return speed
    }
}

@MainActor
final class AutoClicker {
    private var mode: ClickerMode { ClickerMode(rawValue: defaults.integer(forKey: "ModeIndex")) ?? .toggle }
    private var mouseButton: CGMouseButton { defaults.integer(forKey: "MouseButtonIndex") == 1 ? .right : .left }

    private let defaults: UserDefaults
    private let uptime: () -> TimeInterval
    private let post: (CGEvent) -> Void
    private var pressed: (code: CGKeyCode, mode: ClickerMode, modifiers: NSEvent.ModifierFlags)?
    private var clickerTimer: Timer?
    private var clickCount = 0
    private var clickStartTime: TimeInterval = 0
    private var lastCPSUpdate: TimeInterval = 0
    private var lockedButton: CGMouseButton?

    var onCPSUpdate: ((Double?) -> Void)?

    var isActive: Bool {
        clickerTimer != nil || lockedButton != nil
    }

    init(defaults: UserDefaults = .standard,
         uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
         post: @escaping (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) }) {
        self.defaults = defaults
        self.uptime = uptime
        self.post = post
    }

    func handleKeyEvent(_ event: NSEvent, allowActivation: Bool = true) {
        switch event.type {
        case .keyDown where !event.isARepeat:
            // A fresh press of the same key supersedes a lost key-up.
            if pressed?.code == event.keyCode {
                if pressed?.mode == .hold { stop() }
                pressed = nil
            }
            guard allowActivation, let shortcut = ActivationKey(defaults: defaults),
                  shortcut.matches(event) else { return }

            let mode = self.mode
            switch mode {
            case .toggle:
                if isActive { stop() } else { startClicker() }
            case .hold, .lock:
                pressed = (event.keyCode, mode, shortcut.modifiers)
                if mode == .hold { startClicker() }
            }

        case .flagsChanged:
            if let pressed = pressed, pressed.mode == .hold,
               !event.modifierFlags.isSuperset(of: pressed.modifiers) {
                stop()
            }

        case .keyUp where pressed?.code == event.keyCode:
            // The matching key can be released after its modifiers.
            guard pressed?.mode == .lock, mode == .lock, !isActive else {
                stop()
                return
            }
            pressed = nil
            let button = mouseButton
            guard let down = mouseEvent(button, down: true) else { return }
            lockedButton = button
            post(down)
            notifyStatusChanged()

        default:
            break
        }
    }

    func stop() {
        pressed = nil
        guard isActive else { return }
        clickerTimer?.invalidate()
        clickerTimer = nil
        clickCount = 0
        if let button = lockedButton {
            if let up = mouseEvent(button, down: false) { post(up) }
            lockedButton = nil
        } else {
            onCPSUpdate?(nil)
        }
        notifyStatusChanged()
    }

    private func startClicker() {
        guard !isActive else { return }
        let cps = ClickSpeed.normalize(in: defaults)
        clickStartTime = uptime()
        lastCPSUpdate = clickStartTime
        clickerTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / Double(cps), repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.click() }
        }
        notifyStatusChanged()
    }

    // Keep the entire click on the same run loop as key-up and timer cancellation.
    private func click() {
        let limited = mode == .toggle && defaults.bool(forKey: "LimitEnabled")
        let limit = defaults.integer(forKey: "ClickLimit")
        if limited && clickCount >= limit { return stop() }
        let button = mouseButton
        guard let down = mouseEvent(button, down: true),
              let up = mouseEvent(button, down: false, at: down.location) else { return stop() }
        post(down)
        post(up)
        clickCount += 1
        if limited && clickCount >= limit { return stop() }

        // Sample completed pairs at most four times a second, on the same run loop.
        guard let onCPSUpdate = onCPSUpdate else { return }
        let now = uptime()
        guard now - lastCPSUpdate >= 0.25 else { return }
        lastCPSUpdate = now
        onCPSUpdate(Double(clickCount) / (now - clickStartTime))
    }

    private func mouseEvent(_ button: CGMouseButton, down: Bool, at location: CGPoint? = nil) -> CGEvent? {
        let type: CGEventType = button == .right
            ? (down ? .rightMouseDown : .rightMouseUp)
            : (down ? .leftMouseDown : .leftMouseUp)
        guard let point = location ?? CGEvent(source: nil)?.location else { return nil }
        return CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button)
    }

    private func notifyStatusChanged() {
        NotificationCenter.default.post(name: .clickerStatusChanged, object: nil, userInfo: ["isActive": isActive])
    }
}

extension Notification.Name {
    static let clickerStatusChanged = Notification.Name("clickerStatusChanged")
}
