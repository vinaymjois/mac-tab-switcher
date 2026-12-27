# TabSwitcher

TabSwitcher is a free, open-source window switcher for macOS and an AltTab alternative for Mac users who want Option+Tab window switching with live thumbnails. Press **Option+Tab** to see a row of live thumbnails for every open window, then pick one with the keyboard or mouse. Each card has a close button for quitting its app.

It runs in the menu bar, makes no network connections, and stores nothing. Window thumbnails are captured on your Mac and never leave it.

## Features

- **Option+Tab** opens the switcher. Release Option to switch to the selected window.
- **Keyboard:** keep holding Option and press Tab to move forward, or press **Shift+Option+Tab** to move back. Press **Escape** to cancel.
- **Search:** type to filter windows by app name or title. Matching text is highlighted. Backspace edits the search.
- **Number keys:** press **1**–**9** to select that card.
- **Styles:** show cards with thumbnails (default) or a compact list with no thumbnails. Choose it from the menu bar under **Switcher Style**.
- **Mouse:** hover to highlight a card and click it to switch.
- **Close button** on each card:
  - If the app has other windows in the switcher, only that window closes.
  - If it's the app's last window, the app quits.
- Thumbnails appear for each window, including minimized windows.

## Requirements

- macOS 12.3 or later. It's been tested on macOS 27 only, so please report problems on older versions.
- Xcode Command Line Tools, to build from source: `xcode-select --install`

## Install

A pre-built app is included in the [application/](application/) folder of this repo. After cloning, copy it to Applications and open it:

```sh
git clone https://github.com/vinaymjois/mac-tab-switcher.git
cd mac-tab-switcher
cp -R application/TabSwitcher.app /Applications/
open /Applications/TabSwitcher.app
```

The pre-built app is not notarized by Apple, so macOS may block it the first time. If that happens, right-click the app, choose **Open**, then confirm. Or build from source, which takes a few minutes the first time:

```sh
./scripts/bundle.sh
cp -R build/TabSwitcher.app /Applications/
```

Building on your own Mac avoids the Gatekeeper warning, and it signs the app with your own certificate, so permissions stick across rebuilds.

`bundle.sh` builds the app and signs it. If you have an Apple Development certificate in your keychain, it uses that. Otherwise it signs ad hoc. Signing with a stable certificate keeps your permissions in place across rebuilds. Set `SIGN_IDENTITY` to choose a specific identity.

## Grant permissions

TabSwitcher needs two permissions. A setup window opens on first launch and shows the status of each one. You can reopen it from the menu bar icon with **Permissions…**.

1. **System & App Protection override** (for switching to a window, closing it, and filtering out hidden windows). Open **System Settings → Privacy & Security → System & App Protection override** and turn on **TabSwitcher**.
2. **Screen & System Audio Recording** (for thumbnails). Open **System Settings → Privacy & Security → Screen & System Audio Recording** and turn on **TabSwitcher**.

After you turn on Screen & System Audio Recording, macOS may require TabSwitcher to restart. Use the **Restart Tab Switcher** button in the setup window.

If TabSwitcher doesn't appear in the list, click **+** and add `/Applications/TabSwitcher.app`.

## Use

- **Option+Tab:** open the switcher and move forward through the windows.
- **Release Option:** switch to the selected window.
- **Shift+Option+Tab:** move backwards.
- **Type letters:** filter windows by app name or title. Press **Return** to switch to the selected window.
- **1–9:** select that card.
- **Escape:** cancel without switching.
- **Menu bar icon:** choose **Permissions…**, **Switcher Style**, **Launch at Login** (macOS 13 or later), or **Quit**.

## Troubleshooting

- **No thumbnails, or the setup window keeps appearing:** check that TabSwitcher is on under Screen & System Audio Recording. If it's already on, turn it off and on again, then restart TabSwitcher.
- **Clicking a card or its close button does nothing:** check that TabSwitcher is on under System & App Protection override.
- **Permissions reset after every rebuild:** the app is signed ad hoc. Install an Apple Development certificate, or set `SIGN_IDENTITY`.

## Uninstall

Quit TabSwitcher from the menu bar, then:

```sh
rm -rf /Applications/TabSwitcher.app
```

Then remove TabSwitcher from System & App Protection override and Screen & System Audio Recording in System Settings.

## Privacy

- TabSwitcher doesn't connect to the internet. The source code contains no networking code.
- Window thumbnails and titles are used on your Mac only, and are never saved or sent anywhere.

## Development

```sh
swift build           # debug build
swift test            # unit tests
./scripts/bundle.sh   # release app in build/
```

The app is written in Swift and SwiftUI. The code is in `Sources/TabSwitcher/`, and the tests are in `Tests/TabSwitcherTests/`.

CI runs the tests and a release build on every pull request and every push to `main`. If CI fails on `main`, a workflow opens a revert PR for the commit.

### Contributing

`main` is protected. Push a branch to your fork or to the repo and open a pull request. A maintainer reviews and approves it before it merges.

## License

MIT. See [LICENSE](LICENSE).
