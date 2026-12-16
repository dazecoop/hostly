<p align="center"><img src="docs/icon256.png" width="128" alt="Hostly icon"></p>

<h1 align="center">Hostly</h1>

<p align="center"><b>The most unfrilled hosts file editor.</b></p>

<p align="center">
  <a href="https://github.com/dazecoop/hostly/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/dazecoop/hostly?label=release&color=3F3FB0"></a>
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2015%2B-0A0A0C">
  <img alt="Swift" src="https://img.shields.io/badge/swift-6-F05138">
  <img alt="Licence" src="https://img.shields.io/badge/licence-MIT-2F7DD1">
  <img alt="Frills" src="https://img.shields.io/badge/frills-0-3F3FB0">
</p>

<p align="center"><img src="docs/preview-light-dark.png" alt="Hostly in dark and light appearance, showing /etc/hosts as plain text"></p>

Hostly opens `/etc/hosts`. You edit it. You save it. That's the app.

There are no profiles, groups, toggles, sync, menu bar icon, onboarding or
subscription. We looked for frills everywhere and found none.

## Install

<a href="https://github.com/dazecoop/hostly/releases/latest">
  <img src="docs/download-macos.png" alt="Download for macOS" width="236">
</a>

1. Download `Hostly-1.0.0.dmg` from the
   [latest release](https://github.com/dazecoop/hostly/releases/latest).
2. Open it and drag **Hostly** into **Applications**.
3. Open Hostly.

### First launch

Hostly isn't notarized by Apple, so macOS blocks it the first time and says it
*could not verify Hostly is free of malware*. That only means Apple hasn't
checked it. You clear it once:

1. Try to open Hostly. macOS blocks it.
2. Open **System Settings › Privacy & Security** and scroll to **Security**.
3. Click **Open Anyway**, then confirm.

## What it does

- **Shows `/etc/hosts` as plain text.** Light or dark, whichever your Mac is
  using. Comments are dimmed, which is about as fancy as it gets.
- **Touch ID to edit.** Click the lock, touch the sensor, type. Copy, paste,
  undo and ⌘F all work, because it's a text box.
- **⌘S to save.** It shows *Saving…*, then *Saved*, and flushes the DNS cache
  so the change works straight away.
- **Keeps a backup.** The version before each save goes to
  `~/Library/Application Support/Hostly/hosts.backup`, just in case.

## Touch ID, and the helper

macOS only offers a password, not Touch ID, for writing files like
`/etc/hosts`. So the first time you unlock, Hostly offers to install a tiny
helper:

- `/Library/PrivilegedHelperTools/local.hostly.write`: a short shell script
  that replaces `/etc/hosts` with what it's given, and does nothing else.
- `/etc/sudoers.d/hostly`: a rule that lets your user run that one script
  without a password.

macOS asks for your password once to install it. After that, Hostly asks for
Touch ID before every edit. Prefer not to install it? Choose **Use Password**
and Hostly asks for your password instead.

To remove the helper, choose **Hostly › Remove Touch ID Helper…**, or run:

```sh
sudo rm /etc/sudoers.d/hostly /Library/PrivilegedHelperTools/local.hostly.write
```

## Build it yourself

Building needs only Apple's Command Line Tools (no Xcode) and macOS 15 or
later. An app you build yourself isn't blocked on first launch:

```sh
xcode-select --install       # if you don't have them yet
git clone https://github.com/dazecoop/hostly.git
cd hostly
./build-app.sh --install     # builds and copies to /Applications
open /Applications/Hostly.app
```

`./make-dmg.sh` builds the release disk image into `build/`.

The icon comes from `Resources/IconArtwork.png`, fitted to the macOS icon grid
by `swift Scripts/make-icon.swift`.

## Licence

MIT. See [LICENSE](LICENSE).
