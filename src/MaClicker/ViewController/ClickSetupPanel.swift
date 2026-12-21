//  ClickSetupPanel.swift
//  MaClicker
//
//  Created by Bastian Aunkofer on 21.12.26.
//  Github: https://github.com/WorldOfBasti
//

import SwiftUI

final class ClickSetupPanel: NSPanel {
    init(setup: ClickSetup) {
        super.init(contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        title = "MaClicker"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false

        let content = NSHostingView(rootView: ClickSetupView(
            setup: setup,
            openSettings: { [weak self] in self?.openSettings() },
            dismiss: { [weak self] in self?.close() }
        ))
        if #available(macOS 13.3, *) { content.safeAreaRegions = [] }
        contentView = content
        setContentSize(content.fittingSize)
        center()
    }

    private func openSettings() {
        // Leave the steps beside Settings without covering its confirmation sheets.
        if let screen {
            setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 16, y: frame.minY))
        }
        let privacy = "x-apple.systempreferences:com.apple.preference.security"
        for path in [privacy + "?Privacy_Accessibility", privacy] {
            if let url = URL(string: path), NSWorkspace.shared.open(url) { break }
        }
    }
}

struct ClickSetupView: View {
    let setup: ClickSetup
    let openSettings: () -> Void
    let dismiss: () -> Void

    private var steps: [LocalizedStringKey] {
        switch setup {
        case .monterey: return ["setup.unlock", "setup.check", "setup.missing"]
        case .accessibility: return ["setup.accessibility", "setup.missing"]
        case .deviceControl: return ["setup.deviceControl", "setup.missing"]
        case .protectionOverride: return ["setup.add", "setup.choose", "setup.review"]
        case .limited: return ["setup.details", "setup.manage"]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 56, height: 56)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(setup == .limited ? "setup.limitedTitle" : "setup.title")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(setup == .limited ? "setup.limitedReason" : "setup.reason")
                        .foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                ForEach(steps.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(verbatim: String(index + 1))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 22, height: 22)
                            .background(Color.accentColor.opacity(0.1), in: Circle())
                        Text(steps[index]).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
            HStack {
                Spacer()
                Button("setup.later", action: dismiss).keyboardShortcut(.cancelAction)
                Button(setup == .monterey ? "setup.preferences" : "setup.settings", action: openSettings)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(22)
        .frame(width: 438)
        .fixedSize(horizontal: false, vertical: true)
    }
}
