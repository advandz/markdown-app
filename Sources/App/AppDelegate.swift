//
//  AppDelegate.swift
//  Markdown
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import AppKit
import SwiftUI

/// App lifecycle, the About panel, the Settings sheet and the Markdown Guide.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settingsWindow: NSWindow?
    private weak var settingsParent: NSWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        Preferences.registerDefaults()
        _ = NSDocumentController.shared
        NSApp.mainMenu = MainMenu.make()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if DemoData.isEnabled {
            MainActor.assumeIsolated { DemoData.openSample() }   // and no update checks
        } else {
            Updater.shared.start()
        }
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { !DemoData.isEnabled }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    // MARK: Actions

    /// The About panel: name, version and icon come from the bundle; the
    /// copyright comes from `AppInfo`.
    @objc func showAbout(_ sender: Any?) {
        NSApp.orderFrontStandardAboutPanel(options: [
            .version: "",   // the build number equals the version; don't repeat it in parentheses
            NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): AppInfo.copyright,
        ])
        NSApp.activate()
    }

    /// Settings opens as a sheet on the front document window, which it blocks until Done, Return,
    /// Escape or ⌘W closes it. With no document window open, a new document opens first.
    @objc func showSettings(_ sender: Any?) {
        if let window = settingsWindow {   // already open
            (settingsParent ?? window).makeKeyAndOrderFront(sender)
            return
        }
        if frontDocumentWindow() == nil {
            NSDocumentController.shared.newDocument(sender)
        }
        guard let parent = frontDocumentWindow() else { return }
        let window = makeSettingsWindow()
        settingsWindow = window
        settingsParent = parent
        NSApp.activate()
        parent.makeKeyAndOrderFront(sender)
        parent.beginSheet(window) { [weak self] _ in
            self?.settingsWindow = nil
            self?.settingsParent = nil
        }
    }

    /// Done, Escape and ⌘W all end up here.
    private func closeSettings() {
        guard let window = settingsWindow, let parent = window.sheetParent else { return }
        parent.endSheet(window)
    }

    private func frontDocumentWindow() -> NSWindow? {
        NSApp.orderedWindows.first {
            $0.windowController?.document != nil && $0.isVisible && !$0.isMiniaturized
        }
    }

    private func makeSettingsWindow() -> NSWindow {
        let close: () -> Void = { [weak self] in self?.closeSettings() }
        let hosting = NSHostingController(rootView: SettingsView(done: close))
        hosting.sizingOptions = [.preferredContentSize]
        let window = SettingsWindow(contentViewController: hosting)
        window.title = String(localized: "Settings")
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.dismiss = close
        return window
    }

    @objc func showMarkdownGuide(_ sender: Any?) {
        let controller = NSDocumentController.shared
        guard let document = try? controller.makeUntitledDocument(ofType: MarkdownDocument.markdownType)
                as? MarkdownDocument else { return }
        document.initialText = MarkdownGuide.text
        document.initialMode = .split
        controller.addDocument(document)
        document.makeWindowControllers()
        document.showWindows()
    }
}

/// The Settings sheet: Escape and ⌘W do what Done does.
private final class SettingsWindow: NSWindow {
    var dismiss: () -> Void = {}

    override func cancelOperation(_ sender: Any?) { dismiss() }
    override func performClose(_ sender: Any?) { dismiss() }

    // A sheet doesn't get File > Close, so it handles ⌘W itself.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "w" {
            dismiss()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
