//  ClickAccess.swift
//  MaClicker
//
//  Created by Bastian Aunkofer on 21.12.26.
//  Github: https://github.com/WorldOfBasti
//

import ApplicationServices
import Foundation

enum ClickAccess {
    case missing, limited, full

    static var current: Self {
        // On 27.3 a plain trust check can succeed for just one app.
        // PostEvent preflight can stay stale after a grant, so don't wait on it.
        if #available(macOS 27.3, *) {
            let options = [kAXTrustedCheckOptionTargetBundleIdentifier as String: kAXTrustedCheckTargetAllApplications]
            if AXIsProcessTrustedWithOptions(options as CFDictionary) { return .full }
            return AXIsProcessTrusted() ? .limited : .missing
        }
        return AXIsProcessTrusted() ? .full : .missing
    }
}

enum ClickSetup {
    case monterey, accessibility, deviceControl, protectionOverride, limited

    init?(access: ClickAccess, version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) {
        switch (access, version.majorVersion, version.minorVersion) {
        case (.full, _, _): return nil
        case (.limited, _, _): self = .limited
        case (.missing, ...12, _): self = .monterey
        case (.missing, 13...26, _): self = .accessibility
        case (.missing, 27, 0...2): self = .deviceControl
        case (.missing, _, _): self = .protectionOverride
        }
    }
}
