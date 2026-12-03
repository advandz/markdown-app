//
//  MarkdownTests.swift
//  Markdown
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import AppKit
import CryptoKit
import XCTest
@testable import Markdown
@testable import MarkdownShared

/// Headless checks for the editor, rendering, document handling, security policies and the updater.
@MainActor
final class MarkdownTests: XCTestCase {
    override func setUp() async throws {
        _ = NSApplication.shared
        Preferences.registerDefaults()
    }

    /// An editor holding `text`, with the caret at `caret` (the end by default).
    private func editor(_ text: String, caret: Int? = nil) -> MarkdownTextView {
        let (_, view) = MarkdownTextView.makeScrollable()
        view.string = text
        view.setSelectedRange(NSRange(location: caret ?? (text as NSString).length, length: 0))
        return view
    }

    // MARK: - Editor

    func testListContinuation() {
        var v = editor("- [ ] Apples")
        v.insertNewline(nil)
        XCTAssertEqual(v.string, "- [ ] Apples\n- [ ] ", "checklist continues")
        v = editor("1. One")
        v.insertNewline(nil)
        XCTAssertEqual(v.string, "1. One\n2. ", "numbered list increments")
        v = editor("  * Nested")
        v.insertNewline(nil)
        XCTAssertEqual(v.string, "  * Nested\n  * ", "indent and marker kept")
        v = editor("- one\n- ")
        v.insertNewline(nil)
        XCTAssertEqual(v.string, "- one\n", "empty item ends the list")
        v = editor("> quote")
        v.insertNewline(nil)
        XCTAssertEqual(v.string, "> quote\n> ", "quote continues")
        v = editor("plain")
        v.insertNewline(nil)
        XCTAssertEqual(v.string, "plain\n", "plain newline")
    }

    func testFormattingCommands() {
        var v = editor("word")
        v.setSelectedRange(NSRange(location: 0, length: 4))
        v.mdBold(nil)
        XCTAssertEqual(v.string, "**word**", "bold wraps")
        v.mdBold(nil)
        XCTAssertEqual(v.string, "word", "bold toggles off")
        v = editor("a\nb")
        v.setSelectedRange(NSRange(location: 0, length: 3))
        v.mdBulletList(nil)
        XCTAssertEqual(v.string, "- a\n- b", "bullets added")
        v.setSelectedRange(NSRange(location: 0, length: 7))
        v.mdBulletList(nil)
        XCTAssertEqual(v.string, "a\nb", "bullets removed")
        v.setSelectedRange(NSRange(location: 0, length: 3))
        v.mdNumberedList(nil)
        XCTAssertEqual(v.string, "1. a\n2. b", "numbered list")
        v = editor("Title")
        v.mdHeading2(nil)
        XCTAssertEqual(v.string, "## Title", "heading 2")
        v.mdHeading1(nil)
        XCTAssertEqual(v.string, "# Title", "heading 1 replaces the level")
        v.mdHeading1(nil)
        XCTAssertEqual(v.string, "Title", "heading toggles off")
        v = editor("- item")
        v.insertTab(nil)
        XCTAssertEqual(v.string, "    - item", "tab indents a list item")
        v.insertBacktab(nil)
        XCTAssertEqual(v.string, "- item", "shift-tab outdents")
    }

    func testHighlighting() {
        let v = editor(MarkdownGuide.text)
        v.applyPreferences()
        XCTAssertEqual(v.textStorage?.length, (MarkdownGuide.text as NSString).length, "highlighter ran")
        let fences = MarkdownHighlighter.fencedBlocks(in: "---\na: 1\n---\ntext\n```js\nx\n```\n~~~\nopen" as NSString)
        XCTAssertEqual(fences.count, 3, "front matter and two fences")
        XCTAssertEqual(fences.count == 3 ? fences[1].fences.count : 0, 2, "a closed fence has two lines")
        XCTAssertEqual(fences.count == 3 ? fences[2].fences.count : 0, 1, "an unclosed fence runs to the end")
        XCTAssertEqual(MarkdownHighlighter.fencedBlocks(in: "---\nnot front matter\n```\ncode\n```" as NSString).count, 1,
                       "an unclosed '---' is a rule")
        XCTAssertTrue(MarkdownHighlighter.fencedBlocks(in: "```not`a fence\ntext" as NSString).isEmpty,
                      "backticks in the info string")
    }

    // MARK: - Rendering

    /// Samples/Welcome.md, which uses every construct the renderer supports.
    private var sample: String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Samples/Welcome.md").standardizedFileURL
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    func testRendering() {
        XCTAssertFalse(sample.isEmpty, "Samples/Welcome.md is readable")
        let html = MarkdownRenderer.html(from: sample)
        for needle in ["<h1 id=", "<table>", "<pre><code class=\"language-swift\"", "type=\"checkbox\" disabled checked",
                       "<blockquote>", "<hr>", "<details>", "<del>", "<ol>"] {
            XCTAssertTrue(html.contains(needle), "renders \(needle)")
        }
        let badge = MarkdownRenderer.html(from: "[![b](x.svg)](https://a.b)")
        XCTAssertTrue(badge.contains("<a href=\"https://a.b\"><img src=\"x.svg\""), badge)
        let table = MarkdownRenderer.html(from: "| a | b |\n|--|--|\n| 1 |  |\n")
        XCTAssertTrue(table.contains("<td>1</td><td></td>"), "empty cells padded: \(table)")
        let script = MarkdownRenderer.html(from: "Hi <b>there</b> & `<x>`")
        XCTAssertTrue(script.contains("&amp;") && script.contains("<code>&lt;x&gt;</code>"), "escaping: \(script)")
    }

    func testLinkedImagesReachTheImageHook() {
        var asked: [String] = []
        _ = MarkdownRenderer.html(from: "![a](a.png)\n\n[![b](b.png)](https://x.y)\n") { asked.append($0); return nil }
        XCTAssertEqual(Set(asked), ["a.png", "b.png"])
    }

    func testSanitizingForQuickLook() {
        let hostile = """
        <p align="center"><img src="logo.png" width="80" onerror="alert(1)"></p>
        <script>steal()</script><style>@import url(https://x.y/a.css)</style>
        <iframe src="https://x.y"></iframe><svg onload="x()"><circle/></svg>
        <a href="javascript:alert(1)">bad</a> <a href="https://ok.example">good</a> <a href="&#106;avascript:x">enc</a>
        <img src="https://tracker.example/p.png"><img src="data:image/png;base64,AA"><details open><summary>More</summary>Hidden</details>
        <meta http-equiv="refresh" content="0;url=https://x.y"><form action="https://x.y"><input name="q"></form>

        [md link](javascript:alert(2)) and [fine](https://fine.example) and ![remote](https://tracker.example/q.png)
        """
        let safe = MarkdownRenderer.html(from: hostile, imageSource: { $0 == "logo.png" ? "cid:image-0" : nil }, sanitize: true)
        for forbidden in ["<script", "steal()", "<style", "@import", "<iframe", "<svg", "onload", "onerror",
                          "javascript:", "&#106;", "tracker.example", "<meta", "<form", "<input"] {
            XCTAssertFalse(safe.contains(forbidden), "removes \(forbidden)")
        }
        for kept in ["<p align=\"center\">", "<img src=\"cid:image-0\" width=\"80\">", "href=\"https://ok.example\"",
                     "data:image/png", "<details open=\"\">", "<summary>", "href=\"https://fine.example\""] {
            XCTAssertTrue(safe.contains(kept), "keeps \(kept)")
        }
        XCTAssertTrue(MarkdownRenderer.html(from: "<b onclick=\"x\">b</b>").contains("onclick"), "app rendering untouched")
    }

    func testPagePolicy() {
        let quickLook = PreviewTheme.page(body: "<p>x</p>", policy: .quickLook)
        XCTAssertTrue(quickLook.contains("default-src 'none'") && quickLook.contains("img-src cid: data:;")
                      && !quickLook.contains("script-src"), "QuickLook forbids scripts and remote loads")
        let base = LocalResources.baseURL(for: URL(fileURLWithPath: "/tmp/notes"))
        let app = PreviewTheme.page(body: "", baseURL: base, policy: .app(remoteImages: false))
        let policyIndex = app.range(of: "Content-Security-Policy")?.lowerBound
        let baseIndex = app.range(of: "<base ")?.lowerBound
        XCTAssertTrue(policyIndex != nil && baseIndex != nil && policyIndex! < baseIndex!, "the policy comes before <base>")
        XCTAssertFalse(app.contains("https:"), "no remote images when they're off")
        XCTAssertTrue(PreviewTheme.page(body: "", policy: .app(remoteImages: true)).contains("img-src mdpreview: data: https:"))
        XCTAssertFalse(PreviewTheme.page(body: "").contains("Content-Security-Policy"), "exports carry no policy")
    }

    // MARK: - Documents and files

    func testTextEncodings() {
        let latin1 = "# Café crème\n"
        XCTAssertEqual(TextDecoding.decode(latin1.data(using: .isoLatin1)!).text, latin1, "Latin-1 reads as text")
        let quotes = "He said \u{201C}hi\u{201D} \u{2014} ok\n"
        let decoded = TextDecoding.decode(quotes.data(using: .windowsCP1252)!)
        XCTAssertEqual(decoded.text, quotes)
        XCTAssertEqual(decoded.encoding, .windowsCP1252)
        XCTAssertEqual(TextDecoding.decode("# Café\n".data(using: .utf16)!).encoding, .utf16, "UTF-16 with its byte-order mark")
        XCTAssertEqual(TextDecoding.decode(Data("# Café ✓\n".utf8)).encoding, .utf8)

        let document = MarkdownDocument()
        let original = quotes.data(using: .windowsCP1252)!
        XCTAssertNoThrow(try document.read(from: original, ofType: MarkdownDocument.markdownType))
        XCTAssertEqual(try? document.data(ofType: MarkdownDocument.markdownType), original, "saves in the file's encoding")
    }

    func testLinkPolicy() {
        func link(_ string: String) -> LinkPolicy.Action { LinkPolicy.action(for: URL(string: string)!) }
        XCTAssertEqual(link("https://a.b/c"), .open)
        XCTAssertEqual(link("mailto:a@b.c"), .open)
        XCTAssertEqual(link("file:///tmp/notes/readme.md"), .openDocument)
        XCTAssertEqual(link("file:///tmp/x/photo.png"), .openFile)
        XCTAssertEqual(link("file:///tmp/x/doc.pdf"), .openFile)
        for runnable in ["run.command", "tool.sh", "setup.pkg", "Thing.app", "page.html", "art.svg", "disk.dmg"] {
            XCTAssertEqual(link("file:///tmp/x/\(runnable)"), .reveal, "\(runnable) is only shown in Finder")
        }
        XCTAssertEqual(link("smb://server/share"), .confirm)
        XCTAssertEqual(link("ssh://host"), .confirm)
        XCTAssertEqual(link("javascript:alert(1)"), .ignore)
        XCTAssertEqual(link("data:text/html,x"), .ignore)
    }

    func testDocumentFolders() throws {
        let fm = FileManager.default
        let sandbox = fm.temporaryDirectory.appendingPathComponent("MarkdownTests-\(UUID().uuidString)")
        let repo = sandbox.appendingPathComponent("repo"), docs = repo.appendingPathComponent("docs")
        let plain = sandbox.appendingPathComponent("plain"), outside = sandbox.appendingPathComponent("outside")
        for folder in [repo.appendingPathComponent(".git"), docs, repo.appendingPathComponent("images"), plain, outside] {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try fm.createSymbolicLink(at: repo.appendingPathComponent("escape"), withDestinationURL: outside)
        fm.createFile(atPath: outside.appendingPathComponent("b.png").path, contents: Data([0x89]))
        defer { try? fm.removeItem(at: sandbox) }

        let root = DocumentFolder.root(for: docs)
        XCTAssertEqual(root.resolvingSymlinksInPath().path, repo.resolvingSymlinksInPath().path, "the repository is the root")
        XCTAssertEqual(DocumentFolder.root(for: plain).resolvingSymlinksInPath().path, plain.resolvingSymlinksInPath().path)
        XCTAssertTrue(DocumentFolder.contains(root, repo.appendingPathComponent("images/a.png")))
        XCTAssertFalse(DocumentFolder.contains(root, outside.appendingPathComponent("b.png")))
        XCTAssertFalse(DocumentFolder.contains(root, docs.appendingPathComponent("../../outside/b.png")))
        XCTAssertFalse(DocumentFolder.contains(root, repo.appendingPathComponent("escape/b.png")), "symbolic links out are refused")
    }

    func testLocalResources() {
        let base = LocalResources.baseURL(for: URL(fileURLWithPath: "/Volumes/My Disk/Notes"))
        XCTAssertEqual(base.absoluteString, "mdpreview://local/Volumes/My%20Disk/Notes/")
        let image = URL(string: "img/a%20b.png", relativeTo: base)!.absoluteURL
        XCTAssertEqual(LocalResources.fileURL(for: image)?.path, "/Volumes/My Disk/Notes/img/a b.png")
        let anchor = LocalResources.fileURL(for: URL(string: "#intro", relativeTo: base)!.absoluteURL)
        XCTAssertEqual(anchor?.fragment, "intro")
        XCTAssertEqual(anchor?.path, "/Volumes/My Disk/Notes")
        XCTAssertNil(LocalResources.fileURL(for: URL(string: "https://a.b/c.png")!))
        for servable in ["png", "svg", "jpg", "gif", "mp4", "css", "woff2", "ttf"] {
            XCTAssertNotNil(LocalResources.mimeType(forExtension: servable), "serves .\(servable)")
        }
        for refused in ["md", "txt", "swift", "plist", "html", ""] {
            XCTAssertNil(LocalResources.mimeType(forExtension: refused), "refuses .\(refused)")
        }
    }

    // MARK: - Updates

    /// Hex SHA-256 of a file, as `UpdateSigning.message` expects.
    private func hash(_ url: URL) -> String {
        SHA256.hash(data: (try? Data(contentsOf: url)) ?? Data()).map { String(format: "%02x", $0) }.joined()
    }

    /// A good signature passes; a changed file, version, key or garbage fails.
    func testUpdateSignature() throws {
        let key = Curve25519.Signing.PrivateKey()
        let pub = key.publicKey.rawRepresentation.base64EncodedString()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("sigtest-\(UUID().uuidString).dmg")
        try Data((0..<3_000_000).map { UInt8($0 % 251) }).write(to: file)   // several hashing chunks
        defer { try? FileManager.default.removeItem(at: file) }
        let sig = try key.signature(for: UpdateSigning.message(version: "1.2.0", sha256: hash(file))).base64EncodedString()

        XCTAssertTrue(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig + "\n", publicKey: pub))
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.1", signature: sig, publicKey: pub))
        let other = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig, publicKey: other))
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: "", publicKey: pub))
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: "not base64!!", publicKey: pub))
        // The test key isn't the app's real key, so the built-in public key must reject this signature.
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig))
        try Data("tampered disk image".utf8).write(to: file)
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig, publicKey: pub))
    }

    func testBuiltInPublicKeyIsValid() {
        let data = Data(base64Encoded: UpdateSigning.publicKey)
        XCTAssertNotNil(data.flatMap { try? Curve25519.Signing.PublicKey(rawRepresentation: $0) })
    }

    func testVersions() {
        XCTAssertEqual(AppVersion("v1.0"), AppVersion("1.0.0"))
        XCTAssertLessThan(AppVersion("1.0")!, AppVersion("1.0.1")!)
        XCTAssertLessThan(AppVersion("1.9.9")!, AppVersion("1.10")!)
        XCTAssertNil(AppVersion("1.2.0-beta"))
        XCTAssertNil(AppVersion("latest"))
        XCTAssertEqual(AppVersion.newest(in: ["v1.0", "v1.2.0-beta", "v1.1.3", "nightly"])?.tag, "v1.1.3")
    }

    func testOnlyGitHubDownloadsAreTrusted() {
        let releaseURL = URL(string: "https://github.com/advandz/markdown-app/releases/download/v1.1/x.dmg")!
        XCTAssertTrue(Updater.isTrusted(releaseURL))
        XCTAssertTrue(Updater.isTrusted(URL(string: "https://objects.githubusercontent.com/x.dmg")!))
        XCTAssertFalse(Updater.isTrusted(URL(string: "http://github.com/x.dmg")!))
        XCTAssertFalse(Updater.isTrusted(URL(string: "https://github.com.evil.example/x.dmg")!))
        // Plain HTTP to localhost is allowed only when testing with a feed override.
        XCTAssertFalse(Updater.isTrusted(URL(string: "http://localhost:8000/x.dmg")!))
        XCTAssertTrue(Updater.isTrusted(URL(string: "http://localhost:8000/x.dmg")!, testing: true))
    }
}
