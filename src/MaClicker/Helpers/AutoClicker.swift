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

final class AutoClicker {
    private var mode: ClickerMode { ClickerMode(rawValue: defaults.integer(forKey: "ModeIndex")) ?? .toggle }
    private var mouseButton: CGMouseButton { defaults.integer(forKey: "MouseButtonIndex") == 1 ? .right : .left }

    private let defaults: UserDefaults
    private let post: (CGEvent) -> Void
    private var pressed: (code: CGKeyCode, mode: ClickerMode, modifiers: NSEvent.ModifierFlags)?
    private var clickerTimer: Timer?
    private var clickCount = 0
    private var lockedButton: CGMouseButton?

    var isActive: Bool {
        clickerTimer != nil || lockedButton != nil
    }

    init(defaults: UserDefaults = .standard, post: @escaping (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) }) {
        self.defaults = defaults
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
            lockedButton = button
            send(button, down: true)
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
            send(button, down: false)
            lockedButton = nil
        }
        notifyStatusChanged()
    }

    private func startClicker() {
        guard !isActive else { return }
        let cps = ClickSpeed.normalize(in: defaults)
        clickerTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / Double(cps), repeats: true) { [weak self] _ in
            self?.click()
        }
        notifyStatusChanged()
    }

    // Keep the entire click on the same run loop as key-up and timer cancellation.
    private func click() {
        let limited = mode == .toggle && defaults.bool(forKey: "LimitEnabled")
        let limit = defaults.integer(forKey: "ClickLimit")
        if limited && clickCount >= limit { return stop() }
        let button = mouseButton
        send(button, down: true)
        send(button, down: false)
        clickCount += 1
        if limited && clickCount >= limit { stop() }
    }

    private func send(_ button: CGMouseButton, down: Bool) {
        let type: CGEventType = button == .right
            ? (down ? .rightMouseDown : .rightMouseUp)
            : (down ? .leftMouseDown : .leftMouseUp)
        guard let point = CGEvent(source: nil)?.location,
              let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button) else { return }
        post(event)
    }

    private func notifyStatusChanged() {
        NotificationCenter.default.post(name: .clickerStatusChanged, object: nil, userInfo: ["isActive": isActive])
    }
}

extension Notification.Name {
    static let clickerStatusChanged = Notification.Name("clickerStatusChanged")
}
