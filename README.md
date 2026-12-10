# Aldo's Adventure for macOS

The 1987 DOS game **Aldo's Adventure** v1.1 by David and Benjamin Ibach, unmodified, packaged as a
double-clickable Mac app. It runs in [DOSBox Staging](https://www.dosbox-staging.org), a free,
open-source DOS emulator.

## Install

1. Download **Aldos-Adventure-macOS.zip** from the
   [latest release](https://github.com/scottew/aldo/releases/latest) and unzip it. DOSBox Staging
   is included, so nothing else needs downloading.
2. Drag **Aldo's Adventure.app** into Applications and double-click it.
3. **First launch only:** the app isn't signed with an Apple Developer ID, so macOS blocks it.
   Open **System Settings → Privacy & Security**, click **Open Anyway**, and confirm. Or run:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/Aldo's Adventure.app"
   ```

A smaller build without DOSBox Staging,
[`dist/Aldos-Adventure-macOS-lite.zip`](dist/Aldos-Adventure-macOS-lite.zip), uses the DOSBox
Staging in your Applications folder or offers to download it once from its official release.

## Controls

| Key        | Action                                                      |
| ---------- | ----------------------------------------------------------- |
| Arrow keys | Run and climb                                               |
| Space      | Jump (release the arrow key to land on a higher level)      |
| P          | Pause; press P again to carry on                            |
| Esc        | Leave the game                                              |
| ⌘Q         | Quit                                                        |

The game's own pause (Num Lock, then ↑) still works on keyboards that have Num Lock.

## How it works

- **DOSBox Staging** (the official release, unmodified) is bundled inside the app at
  `Contents/Resources/DOSBox Staging.app`.
- **`aldo-launcher`** (`src/launcher.sh`) is the app's executable. On first launch it copies DOSBox
  Staging into `~/Library/Application Support/Aldo's Adventure/Aldo Engine.app`, renames that copy
  "Aldo's Adventure", gives it Aldo's icon, and re-signs it for the Mac. The game always runs in that
  copy, so the menu bar, Dock and app switcher show Aldo's Adventure. The copy is made on your Mac
  without the "downloaded from the internet" tag, so macOS doesn't block it. Delete that folder to
  start over.
- **`PKEY.COM`** (`src/dos/pkey.asm`) is a 214-byte DOS program that adds the P pause. The game reads
  the keyboard directly and never passes keys on, so PKEY watches for the game installing its
  keyboard handler and stays in front of it. P is the only key it keeps for itself.
- **DOSBox settings** (`src/conf/`): EGA machine, and enough emulated CPU speed that the game never
  falls into the "slow motion" its instructions warn about. Game speed is tied to the display
  refresh, so more CPU doesn't make it run faster.
- **Icon:** Aldo's portrait from the game's title screen (`src/aldo-portrait.png`), with the tall EGA
  pixels corrected to the right shape.

## Build

GitHub Actions builds the full app on every push (`.github/workflows/build.yml`): on a macOS
runner it downloads DOSBox Staging, bundles it, launches the app and checks it, and attaches the
zip to the run. To publish a release, run the workflow by hand on `main` with **publish** ticked.

To build locally you need `python3` with Pillow, `nasm`, `zip` and `unzip` (macOS or Linux):

```sh
./build.sh            # lite build: reads game/Aldo.zip, writes dist/Aldos-Adventure-macOS-lite.zip

# full build, with an official DOSBox Staging app you've downloaded and its LICENSE file:
DOSBOX_APP="/Applications/DOSBox Staging.app" DOSBOX_LICENSE=LICENSE DOSBOX_VERSION=v0.83.1 \
  ./build.sh game/Aldo.zip out
```

## Credits

- *Aldo's Adventure* © 1987 David and Benjamin Ibach. It was distributed as shareware. The authors'
  original notes are in `game/Aldo.zip` (`Aldo.doc`). This project isn't affiliated with them.
- DOSBox Staging is GPL-2.0 software by the DOSBox Staging team. The release zip includes it,
  unmodified, with its license and a link to its source code; it isn't stored in this repo.
