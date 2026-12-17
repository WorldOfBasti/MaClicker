//
//  KeyPopoverViewController.swift
//  MaClicker
//
//  Created by Bastian Aunkofer on 12.11.21.
//  Github: https://github.com/WorldOfBasti
//

import AppKit

final class KeyPopoverViewController: NSViewController {
    var onSelection: ((ActivationKey?) -> Void)?
    private var monitor: Any?

    override func viewWillAppear() {
        super.viewWillAppear()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if !event.isARepeat {
                self?.onSelection?(ActivationKey(event: event))
            }
            return nil
        }
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
