//
//  SettingsView.swift
//  Markdown
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// App settings, presented as a sheet on the front document window (⌘,). The pane switcher
/// mimics the icon toolbar of a macOS Settings window.
struct SettingsView: View {
    /// Closes Settings (the Done button).
    let done: () -> Void
    @State private var pane: Pane = .editor

    /// The settings panes, in toolbar order.
    enum Pane: CaseIterable, Identifiable {
        case editor, documents, system, updates
        var id: Self { self }
        var symbol: String {
            switch self {
            case .editor: "textformat"
            case .documents: "doc.text"
            case .system: "gearshape"
            case .updates: "arrow.triangle.2.circlepath"
            }
        }
        var title: LocalizedStringKey {
            switch self {
            case .editor: "Editor"
            case .documents: "Documents"
            case .system: "System"
            case .updates: "Updates"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(Pane.allCases) { p in
                    Button { pane = p } label: {
                        VStack(spacing: 3) {
                            Image(systemName: p.symbol)
                                .font(.system(size: 20))
                                .frame(height: 24)
                            Text(p.title).font(.caption)
                        }
                        .frame(minWidth: 72)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                        .foregroundStyle(pane == p ? Color.accentColor : Color.secondary)
                        .background(pane == p ? Color.primary.opacity(0.08) : .clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                    }
                    // Plain buttons with our own selection highlight, without a focus ring, to look like
                    // the native Settings toolbar.
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .accessibilityAddTraits(pane == p ? .isSelected : [])
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 8)
            Divider()
            Group {
                switch pane {
                case .editor: EditorSettings()
                case .documents: DocumentSettings()
                case .system: SystemSettings()
                case .updates: UpdateSettings()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Spacer()
                Button("Done", action: done)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 520, height: 380)
    }
}

// MARK: - Panes

/// How the editor looks: font, size, line width and spelling.
private struct EditorSettings: View {
    @AppStorage(Preferences.editorFont) private var font = EditorFont.monospaced.rawValue
    @AppStorage(Preferences.fontSize) private var fontSize = 14.0
    @AppStorage(Preferences.limitLineWidth) private var limitLineWidth = true
    @AppStorage(Preferences.checkSpelling) private var checkSpelling = true

    var body: some View {
        Form {
            Picker("Font", selection: $font) {
                ForEach(EditorFont.allCases) { Text($0.title).tag($0.rawValue) }
            }
            LabeledContent("Size") {
                HStack(spacing: 6) {
                    Text("\(Int(fontSize)) pt")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Stepper("Size", value: $fontSize, in: 10...32, step: 1)
                        .labelsHidden()
                }
            }
            Toggle("Limit line width", isOn: $limitLineWidth)
            Toggle("Check spelling while typing", isOn: $checkSpelling)
        }
        .formStyle(.grouped)
    }
}

/// How documents open and what the preview shows.
private struct DocumentSettings: View {
    @AppStorage(Preferences.openMode) private var openMode = ViewMode.preview.rawValue
    @AppStorage(Preferences.showWordCount) private var showWordCount = true
    @AppStorage(Preferences.loadRemoteImages) private var loadRemoteImages = true

    var body: some View {
        Form {
            Picker("Open files in", selection: $openMode) {
                ForEach(ViewMode.allCases) { Text($0.title).tag($0.rawValue) }
            }
            Toggle("Show word count", isOn: $showWordCount)
            Toggle("Load remote images", isOn: $loadRemoteImages)
        }
        .formStyle(.grouped)
    }
}

/// QuickLook previews in Finder, and Markdown as the default app for .md files.
private struct SystemSettings: View {
    @State private var isDefaultApp = false
    private let markdown = UTType("net.daringfireball.markdown") ?? .plainText

    var body: some View {
        Form {
            LabeledContent {
                Button("Extensions…") { openExtensionSettings() }
            } label: {
                Text("Quick Look previews")
                Text("Select a Markdown file in Finder and press Space.")
            }
            LabeledContent {
                Button(isDefaultApp ? String(localized: "Default") : String(localized: "Make Default")) { makeDefault() }
                    .disabled(isDefaultApp)
            } label: {
                Text("Default app for .md files")
                Text("Open Markdown files in this app with a double-click.")
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: refreshDefault)
    }

    private func refreshDefault() {
        let current = NSWorkspace.shared.urlForApplication(toOpen: markdown)
        isDefaultApp = current.flatMap { Bundle(url: $0)?.bundleIdentifier } == Bundle.main.bundleIdentifier
    }

    private func makeDefault() {
        Task {
            try? await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: markdown)
            refreshDefault()
        }
    }

    /// System Settings › Login Items & Extensions, where QuickLook extensions are turned on.
    /// The pane's URL has changed between macOS versions, so try the known ones in order.
    private func openExtensionSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.LoginItems-Settings.extension?ExtensionItems",
            "x-apple.systempreferences:com.apple.LoginItems-Settings.extension",
            "x-apple.systempreferences:com.apple.ExtensionsPreferences",
        ]
        for candidate in candidates {
            if let url = URL(string: candidate), NSWorkspace.shared.open(url) { return }
        }
    }
}

/// Automatic update checks, and a manual one.
private struct UpdateSettings: View {
    @AppStorage(Preferences.checkForUpdates) private var checkForUpdates = true
    @AppStorage(Preferences.lastUpdateCheck) private var lastUpdateCheck = 0.0

    var body: some View {
        Form {
            Toggle("Check for updates automatically", isOn: $checkForUpdates)
            LabeledContent {
                Button("Check Now") { Updater.shared.checkForUpdates(nil) }
            } label: {
                Text(verbatim: "Markdown \(AppVersion.current)")
                Text(lastCheckedDescription)
            }
        }
        .formStyle(.grouped)
    }

    private var lastCheckedDescription: String {
        guard lastUpdateCheck > 0 else { return String(localized: "Not checked yet") }
        let date = Date(timeIntervalSince1970: lastUpdateCheck)
        return String(localized: "Last checked \(date.formatted(.relative(presentation: .named)))")
    }
}
