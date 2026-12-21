//
//  MainViewController.swift
//  MaClicker
//
//  Created by Bastian Aunkofer on 07.11.21.
//  Github: https://github.com/WorldOfBasti
//

import Cocoa
import Sparkle

class MainViewController: NSViewController {
    @IBOutlet weak var activationKeyLabel: NSTextField!
    @IBOutlet weak var cpsTextField: NSTextField!
    @IBOutlet weak var limitTextField: NSTextField!
    @IBOutlet weak var cpsStepper: NSStepper!
    @IBOutlet weak var limitStepper: NSStepper!
    @IBOutlet weak var creditLabel: NSTextField!
    
    var stopClicking: (() -> Void)?
    var cpsDisplayChanged: ((Bool) -> Void)?
    let accessButton = NSButton(title: "", target: nil, action: nil)
    var access = ClickAccess.missing {
        didSet { if isViewLoaded { updateAccessButton() } }
    }
    var keyPopover: NSPopover!
    private let updaterController = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    
    /// View did load
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Set up key selection popover
        let picker = storyboard?.instantiateController(withIdentifier: "GetKeyPopoverViewController") as! KeyPopoverViewController
        picker.onSelection = { [weak self] shortcut in
            if let shortcut = shortcut {
                self?.stopClicking?()
                shortcut.save()
                self?.activationKeyLabel.stringValue = shortcut.title
            }
            self?.keyPopover.performClose(nil)
        }
        keyPopover = NSPopover()
        keyPopover.behavior = .transient
        keyPopover.contentViewController = picker
        
        // Set up text fields (and only allow integer inputs)
        let forceIntegerFormatter = ForceIntegerFormatter()
        cpsTextField.formatter = forceIntegerFormatter
        limitTextField.formatter = forceIntegerFormatter
        
        // Set up steppers
        cpsStepper.increment = 5
        cpsStepper.minValue = Double(ClickSpeed.range.lowerBound)
        cpsStepper.maxValue = Double(ClickSpeed.range.upperBound)
        cpsStepper.valueWraps = false
        limitStepper.increment = 10
        limitStepper.maxValue = Double.infinity
        
        accessButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(accessButton)
        NSLayoutConstraint.activate([
            accessButton.leadingAnchor.constraint(equalTo: creditLabel.leadingAnchor),
            accessButton.centerYAnchor.constraint(equalTo: creditLabel.centerYAnchor)
        ])
        updateAccessButton()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        activationKeyLabel.stringValue = ActivationKey()?.title ?? ""
    }

    private func updateAccessButton() {
        creditLabel.isHidden = access != .full
        accessButton.isHidden = access == .full
        accessButton.title = access == .limited
            ? NSLocalizedString("setup.limited", comment: "")
            : NSLocalizedString("setup.retry", comment: "")
    }

    @IBAction func modeOrButtonChanged(_ sender: Any) {
        stopClicking?()
    }

    @IBAction func toggleCPSDisplay(_ sender: NSButton) {
        cpsDisplayChanged?(sender.state == .on)
    }

    /// Select activation key
    @IBAction func selectButtonClicked(_ sender: Any) {
        guard let button = sender as? NSButton else {
            return
        }
        
        keyPopover.show(relativeTo: button.bounds, of: button, preferredEdge: .minX)
    }
    
    /// Check for updates
    @IBAction func updateButtonClicked(_ sender: Any) {
        updaterController.checkForUpdates(self)
    }
    
    /// Quit application
    @IBAction func quitButtonClicked(_ sender: Any) {
        NSApplication.shared.terminate(sender)
    }
}


extension MainViewController: NSTextFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else { return }
        if field === cpsTextField {
            guard !field.stringValue.isEmpty else { return }
            let speed = ClickSpeed.normalize(Int(field.stringValue))
            if field.stringValue != String(speed) { field.integerValue = speed }
        } else if field === limitTextField {
            UserDefaults.standard.set(Int(field.stringValue) ?? 0, forKey: "ClickLimit")
        }
    }

    func control(_ control: NSControl, textShouldEndEditing editor: NSText) -> Bool {
        // Restore a cleared field before the binding can discard the saved speed.
        if control === cpsTextField && editor.string.isEmpty {
            editor.string = String(ClickSpeed.normalize())
        }
        return true
    }
}
