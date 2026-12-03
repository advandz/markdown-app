//
//  DemoData.swift
//  Markdown
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import AppKit

/// Launch options for screenshots and demos.
///
/// `--demo` opens one made-up sample document and turns off everything that would touch the network
/// or the disk: update checks, remote images, window restoration and autosaving. `--light` and
/// `--dark` force the appearance.
enum DemoData {
    static let isEnabled = CommandLine.arguments.contains("--demo")

    /// Applies the launch options. Runs before the app finishes launching, so window restoration
    /// sees the demo settings.
    @MainActor
    static func applyLaunchOptions() {
        let arguments = CommandLine.arguments
        if arguments.contains("--light") { NSApp.appearance = NSAppearance(named: .aqua) }
        if arguments.contains("--dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        guard isEnabled else { return }
        // The argument domain overrides saved settings for this run only, without changing them.
        let defaults = UserDefaults.standard
        var overrides = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        overrides[Preferences.checkForUpdates] = false
        overrides[Preferences.loadRemoteImages] = false
        overrides["ApplePersistenceIgnoreState"] = true   // don't reopen the last session's windows
        overrides["NSQuitAlwaysKeepsWindows"] = false     // and don't save this one's
        defaults.setVolatileDomain(overrides, forName: UserDefaults.argumentDomain)
    }

    /// Opens the sample document in Split view, as in the README screenshots.
    @MainActor
    static func openSample() {
        let controller = NSDocumentController.shared
        controller.autosavingDelay = 0   // never autosave the sample
        guard let document = try? controller.makeUntitledDocument(ofType: MarkdownDocument.markdownType)
                as? MarkdownDocument else { return }
        document.initialText = text
        document.initialMode = .split
        document.displayName = title
        controller.addDocument(document)
        document.makeWindowControllers()
        document.showWindows()
        NSApp.activate()   // in front and active, for screenshots
    }

    static let title = "Weekend in Lisbon"

    /// Made-up trip notes that show the editor and preview at their best.
    static let text = """
    # Weekend in Lisbon

    Three slow days of **tiled streets**, *custard tarts* and trams up the hills.

    > The light in Lisbon is the best in Europe. Bring comfortable shoes.

    ## Plan

    - [x] Book the flat in the old town
    - [x] Tram tickets
    - [ ] Sunset at the castle
    - [ ] Day trip to the coast

    ## Budget

    | Item | Nights | Cost |
    |:--|:--:|--:|
    | Flat | 3 | €360 |
    | Food | — | €180 |
    | Transport | — | €45 |

    ## Packing

    1. Walking shoes
    2. A light jacket for the evenings
    3. `Camera` and a spare battery

    ---

    *Notes written in Markdown.*
    """
}
