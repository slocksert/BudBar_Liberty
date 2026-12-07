<p align="center"><img src="docs/icon.png" width="128" alt="BudBar Liberty icon"></p>

# BudBar Liberty

A fork of [Budbar](https://github.com/The-Great-Open-Source/Budbar) that adds support for the Soundcore Liberty 4 Pro.

A native macOS menu bar app for controlling Soundcore earbuds. Switch between Noise Cancelling, Transparency and Normal, tweak the options for each mode, and see battery levels for each bud and the case, without picking up your phone.

**Status: early development.** Works with the Soundcore Liberty 4 Pro and the R60i NC (and the closely related P31i). It has not been tested on other models. Expect rough edges.

> Unofficial. Not affiliated with, endorsed by, or sponsored by Anker or Soundcore.

## Features

- Lives in the menu bar, opens a compact popover
- Liberty 4 Pro: Noise Cancelling and Transparency with 5 strength levels each, Normal
- R60i NC / P31i: Noise Cancelling (Adaptive, Manual with 5 levels, Scenes), Transparency (Fully transparent, Vocal), Normal
- Wind noise reduction toggle
- Left, right and case battery rings
- Keyboard shortcuts: Cmd+1, Cmd+2, Cmd+3 for the three modes
- Optional launch at login
- Demo mode so you can try the UI without earbuds

## Supported devices

| Device | Status |
| --- | --- |
| Soundcore R60i NC | Works (tested) |
| Soundcore P31i | Same protocol family, untested |
| Soundcore Liberty 4 Pro | Works (tested) |
| Other Soundcore earbuds | Not supported yet |

Got a different model? Open an issue with the model name. Support depends on its protocol matching, and OpenSCQ30 documents many of them.

BudBar Liberty runs on Macs only. iPhones and iPads cannot open the Bluetooth Classic channel these earbuds use, so there is no iOS version.

## Requirements

- macOS 14 or newer
- Swift 5.9+ toolchain (Xcode 15 or newer, or the command line tools)

## Install

Download the latest `BudBar_Liberty-x.y.z.zip` from the [Releases](https://github.com/slocksert/BudBar_Liberty/releases) page, unzip it, and drag BudBar Liberty to Applications.

BudBar Liberty is not notarized yet, so macOS blocks the first launch. Right-click the app, choose Open, then confirm. If macOS says the app is damaged, run `xattr -cr "/Applications/BudBar Liberty.app"` once.

## Build and run

```sh
swift build        # compile
swift test         # protocol tests
scripts/bundle.sh --open   # build "build/BudBar Liberty.app" and launch it
scripts/install.sh         # build, copy to /Applications and launch
```

Try the UI without earbuds:

```sh
open "build/BudBar Liberty.app" --args --demo
```

## Connecting

BudBar Liberty needs a Bluetooth Classic connection to the earbuds, and the earbuds only accept one controller at a time. If connecting times out, disconnect the earbuds from your phone (or close the Soundcore app there) and press "Try again".

The first launch asks for Bluetooth permission.

## How it works

Soundcore earbuds expose a proprietary protocol over a Bluetooth RFCOMM channel. `SoundcoreProtocol` is a small, dependency free Swift library that frames packets, checks checksums and encodes or decodes the sound mode and battery state. The app target adds an IOBluetooth transport and the SwiftUI interface.

## Credits and license

BudBar Liberty is a modified version of [Budbar](https://github.com/The-Great-Open-Source/Budbar). The protocol knowledge comes from [OpenSCQ30](https://github.com/Oppzippy/OpenSCQ30) by Oppzippy and contributors. Budbar is a Swift port of the relevant parts, so BudBar Liberty is licensed under the GNU General Public License v3.0 or later, the same as OpenSCQ30. See `LICENSE` and `NOTICE.md`.
