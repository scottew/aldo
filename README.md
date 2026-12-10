# Aldo's Adventure for macOS

The 1987 DOS game **Aldo's Adventure** v1.1 by David and Benjamin Ibach, unmodified, packaged as a
double-clickable Mac app. It runs in [DOSBox Staging](https://www.dosbox-staging.org), a free,
open-source DOS emulator.

## Install

1. Download [`dist/Aldos-Adventure-macOS.zip`](dist/Aldos-Adventure-macOS.zip) and unzip it.
2. Drag **Aldo's Adventure.app** into Applications and double-click it.
3. **First launch only:** the app isn't signed with an Apple Developer ID, so macOS blocks it.
   Open **System Settings → Privacy & Security**, click **Open Anyway**, and confirm. Or run:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/Aldo's Adventure.app"
   ```

4. If DOSBox Staging isn't in Applications, the app offers to download it once (about 40 MB) from
   the official release on GitHub.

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

- **`aldo-launcher`** (`src/launcher.sh`) is the app's executable. On first launch it copies DOSBox
  Staging into `~/Library/Application Support/Aldo's Adventure/Aldo Engine.app`, renames that copy
  "Aldo's Adventure", gives it Aldo's icon, and re-signs it for the Mac. The game always runs in that
  copy, so the menu bar, Dock and app switcher show Aldo's Adventure. Delete that folder to start
  over (for example, after updating DOSBox Staging).
- **`PKEY.COM`** (`src/dos/pkey.asm`) is a 214-byte DOS program that adds the P pause. The game reads
  the keyboard directly and never passes keys on, so PKEY watches for the game installing its
  keyboard handler and stays in front of it. P is the only key it keeps for itself.
- **DOSBox settings** (`src/conf/`): EGA machine, and enough emulated CPU speed that the game never
  falls into the "slow motion" its instructions warn about. Game speed is tied to the display
  refresh, so more CPU doesn't make it run faster.
- **Icon:** Aldo's portrait from the game's title screen (`src/aldo-portrait.png`), with the tall EGA
  pixels corrected to the right shape.

## Build

Needs `python3` with Pillow, `nasm`, `zip` and `unzip` (macOS or Linux):

```sh
./build.sh            # reads game/Aldo.zip, writes dist/Aldos-Adventure-macOS.zip
```

## Credits

- *Aldo's Adventure* © 1987 David and Benjamin Ibach. It was distributed as shareware. The authors'
  original notes are in `game/Aldo.zip` (`Aldo.doc`). This project isn't affiliated with them.
- DOSBox Staging is GPL-2.0 software by the DOSBox Staging team. It isn't included here; the app
  downloads the official release or uses one you've installed.
