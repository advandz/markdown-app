<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="Markdown app icon">
</p>

<h1 align="center">Markdown</h1>

<p align="center">Read, write and preview Markdown files on your Mac, and see them formatted right in Finder.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
    <img src="docs/screenshot-light.png" width="760" alt="Markdown in Split view with sample trip notes: the text on the left and the formatted page on the right">
  </picture>
</p>

## Features

- **Write and preview side by side:** see your text, the formatted page, or both, with the page following along as you scroll
- **Formatting made easy:** headings, bold, lists, checklists, links and more from the toolbar or the keyboard, and lists that carry on when you press Return
- **Looks like GitHub:** tables, checklists, code and quotes appear the way they do on GitHub
- **Search** your text or the formatted page
- **Export** as a PDF or a web page, or print
- **Quick Look:** select a Markdown file in Finder and press Space to see it formatted
- **Safe with files from anywhere:** links in a file never open apps or run scripts without asking you
- **Updates itself** when a new version comes out
- In English, Spanish, French, German, Italian, Portuguese, Japanese, Korean and Chinese

## Install

1. Download the latest **Markdown-x.y.z.dmg** from [Releases](https://github.com/advandz/markdown-app/releases).
2. Open it and drag **Markdown** onto **Applications**.
3. Open **Markdown** from your Applications folder. If macOS won't open it, see [macOS Gatekeeper](#macos-gatekeeper) below.
4. To open Markdown files with a double-click, choose **Markdown → Settings… → System** and click **Make Default**.

You need macOS 26 Tahoe or later, on an Apple silicon or Intel Mac.

## macOS Gatekeeper

Markdown isn't notarized by Apple, so macOS may stop it the first time you open it, with a message such as:

- “Markdown” is damaged and can't be opened. You should move it to the Trash.
- “Markdown” can't be opened because Apple cannot check it for malicious software.
- “Markdown” is not safe to open.

The download isn't damaged. macOS shows this for apps from the internet that Apple hasn't checked.

**To open it**

1. When macOS blocks the app, click **Done** (not **Move to Trash**).
2. Open **System Settings → Privacy & Security** and scroll down to **Security**.
3. Next to the message about Markdown, click **Open Anyway**, then enter your password or use Touch ID.

**If it says the app is damaged**

That message has no **Open Anyway** button. Open the **Terminal** app (in Applications → Utilities), paste this line, press Return, then open Markdown again:

```bash
xattr -dr com.apple.quarantine "/Applications/Markdown.app"
```

Only do this for a copy you downloaded from this page's [Releases](https://github.com/advandz/markdown-app/releases).

## Use

- **Open or create a file:** choose **File → Open…** or **File → New**, or double-click a Markdown file once Markdown is your default app. Changes to a file are saved automatically.
- **Switch views:** use the buttons at the top of the window, or press **⌘1** for the text, **⌘2** for both side by side and **⌘3** for the formatted page.
- **Format text:** select some text, then use the **Format** button in the toolbar or the **Format** menu, for example **⌘B** for bold, **⌘I** for italic and **⌘K** for a link.
- **Search:** press **⌘F**, type, then **⌘G** for the next match.
- **Export or print:** click the **Share** button in the toolbar and choose **Export as PDF…**, **Export as HTML…** or **Print…**.
- **Quick Look:** select a Markdown file in Finder and press Space. If nothing appears, choose **Markdown → Settings… → System → Extensions…** and turn on Markdown under **Quick Look**.
- **Links:** web links open in your browser. Links to other files show them in Finder, and other kinds of links ask before they open.
- **Pictures from the web:** to stop files from loading pictures from other websites, turn off **Load remote images** in **Markdown → Settings… → Documents**.
- **Learn Markdown:** choose **Help → Markdown Guide** for a short guide to the syntax.
- **Updates:** Markdown tells you when a new version is available. You can also choose **Markdown → Check for Updates…**.

Want to build it yourself or contribute? See [DEVELOPER.md](DEVELOPER.md).

## License

Copyright © 2026 Advandz Technologies, LLC. Released under the [MIT License](LICENSE).
