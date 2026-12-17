import AppKit
import Sauce
import XCTest

@MainActor
final class HotkeyTests: XCTestCase {
    private let suite = "HotkeyTests.\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private var clicks: [CGEventType] = []
    private lazy var clicker = AutoClicker(defaults: defaults, post: { [weak self] in self?.clicks.append($0.type) })

    override func tearDown() {
        clicker.stop()
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func event(_ type: NSEvent.EventType, _ flags: NSEvent.ModifierFlags = [],
                       code: CGKeyCode = Sauce.shared.keyCode(for: .k), repeated: Bool = false) -> NSEvent {
        NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: 0,
                         windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
                         isARepeat: repeated, keyCode: code)!
    }

    private func configure(_ mode: ClickerMode, _ flags: NSEvent.ModifierFlags = .command) {
        defaults.set(mode.rawValue, forKey: "ModeIndex")
        ActivationKey(event: event(.keyDown, flags))!.save(to: defaults)
    }

    private func send(_ events: NSEvent..., local: Bool = false) {
        for event in events { clicker.handleKeyEvent(event, allowActivation: !local) }
    }

    func testRecording() throws {
        XCTAssertNil(ActivationKey(defaults: defaults))
        defaults.set(0, forKey: "ActivationKey")
        let a = try XCTUnwrap(ActivationKey(defaults: defaults))
        XCTAssertTrue(a.matches(event(.keyDown, code: Sauce.shared.keyCode(for: .a))))
        XCTAssertNil(ActivationKey(event: event(.keyDown, code: Key.escape.QWERTYKeyCode)))

        configure(.toggle, [.control, .option, .shift, .command, .capsLock, .function])
        let first = try XCTUnwrap(ActivationKey(defaults: defaults))
        XCTAssertEqual(first.modifiers, [.control, .option, .shift, .command])
        XCTAssertTrue(first.title.hasPrefix("⌃⌥⇧⌘"))
        configure(.toggle, .shift)
        XCTAssertEqual(ActivationKey(defaults: defaults)?.title, "⇧" + first.title.dropFirst(4))
    }

    func testSupportedKeysRoundTrip() throws {
        for code: CGKeyCode in 0..<128 {
            let down = event(.keyDown, .option, code: code)
            guard let shortcut = ActivationKey(event: down) else { continue }
            shortcut.save(to: defaults)
            let restored = try XCTUnwrap(ActivationKey(defaults: defaults))
            XCTAssertTrue(restored.matches(down), "Key code \(code)")
            XCTAssertEqual(restored.title, shortcut.title)
            XCTAssertNotEqual(restored.title, "⌥")
        }
    }

    func testGermanAliasesAndLayoutChanges() throws {
        // Old shortcuts respond to both ß and minus, or to both plus keys.
        let german: [Int: Key] = [27: .minus, 44: .minus, 30: .keypadPlus, 69: .keypadPlus]
        for (position, key) in german {
            let code = CGKeyCode(position)
            defaults.set(Int(key.QWERTYKeyCode), forKey: "ActivationKey")
            let old = try XCTUnwrap(ActivationKey(defaults: defaults))
            XCTAssertTrue(old.matches(event(.keyDown, code: code)) { german[$0] })
            XCTAssertFalse(old.matches(event(.keyDown, .shift, code: code)) { german[$0] })
        }

        // Include Dvorak / and keypad positions even on a US test machine.
        var recorded = german
        recorded[33] = .slash
        recorded[83] = .keypadOne
        recorded[65] = .keypadDecimal
        recorded[76] = .keypadEnter
        for (code, key) in recorded {
            let down = event(.keyDown, .command, code: CGKeyCode(code))
            try XCTUnwrap(ActivationKey(event: down) { _ in key }).save(to: defaults)
            let saved = try XCTUnwrap(ActivationKey(defaults: defaults))
            for other in recorded.keys {
                let input = event(.keyDown, .command, code: CGKeyCode(other))
                XCTAssertEqual(saved.matches(input) { german[$0] }, code == other, "Recorded \(code), pressed \(other)")
            }
        }
        configure(.toggle)
        XCTAssertNil(defaults.object(forKey: "ActivationPhysicalKey"))
    }

    func testToggleRequiresExactModifiersAndIgnoresRepeat() {
        configure(.toggle)
        let repeated = event(.keyDown, .command, repeated: true)
        send(event(.keyDown), event(.keyDown, [.shift, .command]), repeated)
        XCTAssertFalse(clicker.isActive)
        send(event(.keyDown, [.command, .capsLock]), repeated)
        XCTAssertTrue(clicker.isActive)
        send(event(.keyDown, .command))
        XCTAssertFalse(clicker.isActive)
    }

    func testHoldStopsOnKeyOrModifierRelease() {
        let flags: NSEvent.ModifierFlags = [.command, .option]
        configure(.hold, flags)
        for release in [event(.flagsChanged, .option), event(.keyUp)] {
            send(event(.keyDown, flags), event(.keyUp, code: Sauce.shared.keyCode(for: .a)))
            XCTAssertTrue(clicker.isActive)
            send(release, event(.keyDown, flags, repeated: true))
            XCTAssertFalse(clicker.isActive)
        }
    }

    func testLockIgnoresStaleAndLocalPresses() {
        configure(.lock)
        let down = event(.keyDown, .command)
        for local in [true, false] {
            send(down)
            send(event(.keyDown), event(.keyUp), local: local)
        }
        send(down, event(.keyUp), local: true)
        send(down)
        clicker.stop()
        send(event(.keyUp))
        XCTAssertTrue(clicks.isEmpty)
    }

    func testLockReleasesOriginalButtonOnce() {
        configure(.lock)
        clicker.onCPSUpdate = { _ in XCTFail("Lock does not generate clicks") }
        let down = event(.keyDown, .command), up = event(.keyUp)
        defaults.set(1, forKey: "MouseButtonIndex")
        send(down, event(.flagsChanged), event(.keyUp, code: Sauce.shared.keyCode(for: .a)))
        XCTAssertTrue(clicks.isEmpty)
        send(up, up, local: true)
        XCTAssertEqual(clicks, [.rightMouseDown])
        defaults.set(0, forKey: "MouseButtonIndex")
        send(down, up)
        XCTAssertFalse(clicker.isActive)
        send(down, up)
        clicker.stop()
        clicker.stop()
        XCTAssertEqual(clicks, [.rightMouseDown, .rightMouseUp, .leftMouseDown, .leftMouseUp])
    }

    func testSpeedBounds() {
        defaults.register(defaults: ["ClicksPerSecond": 10])
        XCTAssertEqual(ClickSpeed.normalize(in: defaults), 10)
        XCTAssertEqual(ClickSpeed.normalize(0, in: defaults), 1)
        XCTAssertEqual(ClickSpeed.normalize(150, in: defaults), 100)
        configure(.toggle)
        for (value, expected) in [(0, 1), (-5, 1), (10, 10), (100, 100), (101, 100)] {
            defaults.set(value, forKey: "ClicksPerSecond")
            send(event(.keyDown, .command))
            XCTAssertEqual(defaults.integer(forKey: "ClicksPerSecond"), expected)
            clicker.stop()
        }
    }

    func testRightClickLimitStopsAfterCompletePairs() {
        configure(.toggle)
        defaults.set(1, forKey: "MouseButtonIndex")
        defaults.set(100, forKey: "ClicksPerSecond")
        defaults.set(true, forKey: "LimitEnabled")
        defaults.set(2, forKey: "ClickLimit")
        let stopped = expectation(forNotification: .clickerStatusChanged, object: nil) {
            $0.userInfo?["isActive"] as? Bool == false
        }
        send(event(.keyDown, .command))
        wait(for: [stopped], timeout: 2)
        XCTAssertEqual(clicks, [.rightMouseDown, .rightMouseUp, .rightMouseDown, .rightMouseUp])
        XCTAssertFalse(clicker.isActive)
    }

    func testCPSUsesCompletedPairsAndThrottlesUntilTheLimit() {
        configure(.toggle)
        defaults.set(100, forKey: "ClicksPerSecond")
        defaults.set(true, forKey: "LimitEnabled")
        defaults.set(5, forKey: "ClickLimit")
        var now = 10.0
        var completions = [10.125, 10.25, 10.375, 11.0, 11.5].makeIterator()
        clicker = AutoClicker(defaults: defaults, uptime: { now }, post: { event in
            if event.type == .leftMouseUp { now = completions.next() ?? now }
        })
        var updates: [Double?] = []
        clicker.onCPSUpdate = { value in
            XCTAssertTrue(Thread.isMainThread)
            updates.append(value)
        }
        let stopped = expectation(forNotification: .clickerStatusChanged, object: nil) {
            $0.userInfo?["isActive"] as? Bool == false
        }
        send(event(.keyDown, .command))
        wait(for: [stopped], timeout: 2)

        // Two pairs in 0.25s, four in 1s, then clear immediately on the final pair.
        XCTAssertEqual(updates, [8, 4, nil])
        XCTAssertEqual(now, 11.5)
    }

    func testHoldResetsCPSBetweenRuns() {
        configure(.hold)
        defaults.set(100, forKey: "ClicksPerSecond")
        var now = 0.0
        clicker = AutoClicker(defaults: defaults, uptime: { now }, post: { _ in })
        var updates: [Double?] = []
        for duration in [0.5, 1.0] {
            now += 10
            let sampled = expectation(description: "First completed click")
            clicker.onCPSUpdate = { value in
                updates.append(value)
                if value != nil { sampled.fulfill() }
            }
            send(event(.keyDown, .command))
            now += duration
            wait(for: [sampled], timeout: 2)
            send(event(.flagsChanged))
        }
        XCTAssertEqual(updates, [2, nil, 1, nil])
    }
}
