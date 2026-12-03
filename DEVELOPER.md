# Markdown for developers

How to build, test, translate and release Markdown. To install and use the app, see the [README](README.md).

## Requirements

- macOS 26 Tahoe or later
- Xcode 26, which compiles the Liquid Glass icon and the translations

## Project layout

| Path | Contents |
|:--|:--|
| `Sources/App` | The app: documents, windows, the editor, the preview, menus, settings, demo data and the updater |
| `Sources/QuickLook` | The QuickLook preview extension |
| `Sources/Shared` | Markdown rendering, the page theme, the HTML sanitizer, text decoding and folder rules, used by both |
| `Tests/MarkdownTests` | Editor, rendering, security policy, encoding and updater tests |
| `Samples` | A sample document the tests render |
| `Resources` | Info.plists, String Catalogs, the QuickLook extension's entitlements, the Icon Composer icon and the README icon |
| `Scripts` | Translation, icon and update-signing tools |

## Build

You need Xcode 26, which compiles the Liquid Glass icon and the translations. Select it once:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
xcodebuild -runFirstLaunch
```

Then build:

| Command | What it does |
|:--|:--|
| `./build-app.sh` | Builds the universal, ad-hoc signed app into `build/Markdown.app`, and `build/Markdown-<version>.dmg` |
| `./build-app.sh release --open` | Also opens it |
| `./build-app.sh release --install` | Also installs it to `~/Applications` and registers its QuickLook extension |
| `swift test` | Runs the editor, rendering, security and update-signature tests |
| `./Scripts/update-strings.sh` | Adds new text from the code to `Resources/Localizable.xcstrings` and lists anything untranslated |
| `./Scripts/check-strings.py` | Checks that every string is translated and keeps its placeholders |
| `swift Scripts/sign-update.swift sign <dmg> <version>` | Signs a disk image for the updater (`build-app.sh` does this when the key exists) |
| `./Scripts/make-icon.sh` | Re-renders the README icon and previews of each appearance from `Resources/AppIcon.icon` (`--layers` regenerates the artwork first) |

`build-app.sh` builds each architecture separately with `swift build --triple … --scratch-path .build/<arch>` and merges them with `lipo`. The QuickLook extension is an executable target linked with `NSExtensionMain` as its entry point; the script wraps it in `Contents/PlugIns/MarkdownQuickLook.appex` and signs it with its sandbox entitlements before signing the app.

Run the built **.app**, not the bare binary from `swift build`: document types, translations and the QuickLook extension only work from an app bundle. QuickLook only uses extensions of installed apps, so use `--install` to try it. The package opens in Xcode too (`open Package.swift`). There are no dependencies.

Translations live in `Resources/Localizable.xcstrings` (the app) and the two `InfoPlist.xcstrings` catalogs (document type names, and the extension's name). Edit them in Xcode's String Catalog editor or in the JSON. After changing text in the code, run `./Scripts/update-strings.sh`, translate every new key in every language (counts use plural variations), then `./Scripts/check-strings.py`, which must pass.

The icon is an Icon Composer document, `Resources/AppIcon.icon`, with light, dark, clear and tinted appearances. Open it in Icon Composer to adjust it, then run `./Scripts/make-icon.sh` and check every preview.

## Release

Updates are signed: the app only installs a disk image whose signature matches the public key built into it (`Sources/App/UpdateSigning.swift`), so a forged or tampered download is rejected. The signed message includes the version, so an older image can't be passed off as a newer release.

1. One time: `swift Scripts/sign-update.swift keygen` creates the private key in `~/.com.advandz.markdown/` (outside this repository) and prints the public key to put in `UpdateSigning.swift`. Back the key up and never commit it. Losing it means existing installs can't be updated automatically.
2. Set the version (`CFBundleShortVersionString`, three parts such as `1.0.1`, and `CFBundleVersion`) in `Resources/Info.plist` and `Resources/QuickLook/Info.plist`. Edit the files directly: `PlistBuddy` and `plutil` rewrite them and drop the copyright comment.
3. Run `swift test`, then `./build-app.sh`. It builds the app and DMG and signs the DMG, writing `build/Markdown-<version>.dmg.sig`.
4. Commit, then tag and publish the release, attaching **both** files:

   ```bash
   git tag v1.0.1 && git push origin v1.0.1
   gh release create v1.0.1 build/Markdown-1.0.1.dmg build/Markdown-1.0.1.dmg.sig --title "Markdown 1.0.1" --notes-file notes.md
   ```

The app checks the newest version tag shortly after launch and once a day (unless **Check for updates automatically** is off in Settings), or from **Markdown → Check for Updates…**, and offers to install the DMG attached to its release. The release notes are shown in the prompt. A release without the `.sig` file isn't installed automatically; the app sends people to the release page instead. Updating in place needs the app in a folder you can write to, such as **Applications**. If quitting is cancelled (a document asks about unsaved changes), the update waits and installs the next time Markdown quits.

## Command line

`--demo` opens the made-up sample document from the README screenshots, in Split view. It doesn't check for updates, load remote images, restore or save windows, or autosave. Add `--light` or `--dark` to pick the appearance:

```bash
open "build/Markdown.app" --args --demo --dark
```

The screenshots are the window without its shadow: `screencapture -o -x -l <window id> docs/screenshot-dark.png`.

To try another language once:

```bash
open "build/Markdown.app" --args -AppleLanguages '(de)'
```

To test the updater against your own feed instead of GitHub (it must serve the same API paths, and allows plain HTTP only from this Mac):

```bash
open --env MARKDOWN_UPDATE_FEED=http://127.0.0.1:8765 "build/Markdown.app"
```

## How it works

| Part | How |
|:--|:--|
| **Rendering** | Foundation's CommonMark parser (`AttributedString(markdown:)`) with its presentation intents rebuilt into HTML, plus GitHub touches: task lists, linked images, padded table rows and front matter shown as a code block. |
| **Editor** | A TextKit 2 `NSTextView` with regex-based highlighting, list continuation and formatting commands. |
| **Preview** | A `WKWebView` with page JavaScript off and a Content-Security-Policy (no frames, forms or embeds; web images only when allowed). Files next to the document are served through a private `mdpreview://` scheme, so images on external disks show; only files in the document's folder, or its Git repository, are served. |
| **Links** | Web and mail links open normally, Markdown files open in the app, images and PDFs open in their viewer, anything else on disk is shown in Finder, and other URL schemes ask first. |
| **QuickLook** | QuickLook's web view runs scripts and ignores a page's policy, so raw HTML is cleaned with an allowlist, links are limited to web, mail and anchors, and only local images inside the document's folder are attached. |
| **Encodings** | UTF-8, UTF-16 and UTF-32 (with a byte-order mark), Windows-1252 and Latin-1; files are saved back in their own encoding. |
| **Updates** | GitHub's tags and releases, an Ed25519-signed DMG, and checks of the bundle ID, version and code signature before the app is swapped in place and relaunched. |

## Known limitations

- The app isn't sandboxed, because it serves images from next to documents anywhere on disk. The QuickLook extension is.
- Rendering follows Foundation's CommonMark parser, so a few GitHub extensions aren't supported: footnotes and math appear as plain text, and alerts (`> [!NOTE]`) as an ordinary quote.
- The only connections the app makes on its own are the update check, which asks GitHub for the repository's tags, and web images in documents, which can be turned off.
- It isn't notarized, so macOS asks people to confirm it the first time they open it.

## License

Copyright © 2026 Advandz Technologies, LLC. Released under the [MIT License](LICENSE).
