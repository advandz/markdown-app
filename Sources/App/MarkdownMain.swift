//
//  MarkdownMain.swift
//  Markdown
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import AppKit
import SwiftUI

@main
/// The entry point: an AppKit app with its own delegate, menu bar and launch options.
enum MarkdownMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        DemoData.applyLaunchOptions()
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}
