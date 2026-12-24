# KOTOR 1 AMD Crash Fix

[![Test](https://github.com/EleibelIU/kotor-amd-crash-fix/actions/workflows/test.yml/badge.svg)](https://github.com/EleibelIU/kotor-amd-crash-fix/actions/workflows/test.yml)

Stops Knights of the Old Republic from crashing on save load with late 2026 AMD Radeon drivers. It changes 7 bytes in `swkotor.exe`, so you don't have to roll your driver back.

![Before: flat yellow walls and floor in the Elder Settlement. After: the same walkway with stone walls and a dark floor](images/before-after.jpg)

## Symptoms

On an RX 7900 XTX with Adrenalin 26.12.1, I hit two problems:

- **Crash to desktop when I loaded a save.** This patch fixes it.
- **Solid yellow walls and floors, and missing sand on the beach.** Synchro's [K1 Modern Driver Compatibility](https://deadlystream.com/files/file/3048-k1-modern-driver-compatibility-patch/) patch fixed that for me. It's a separate download.

To check for the same crash, open Event Viewer > Windows Logs > Application and find the `swkotor.exe` error. Look for faulting module `atioglxx.dll` and exception code `0xc0000005`.

## Installation

1. Download **Source code (zip)** from the [latest release](https://github.com/EleibelIU/kotor-amd-crash-fix/releases/latest) and extract all of it.
2. Close KOTOR.
3. Double-click `Install fix.bat`. If it can't find your game, drag `swkotor.exe` onto it.

It backs up your exe in the game folder first. Steam's "Verify integrity of game files" can remove the fix.

If your walls or ground look wrong afterward, get the [standalone version](https://synchro.codeberg.page/kotor-modern-driver-compatibility/installing-standalone.html) of Synchro's patch. The regular one refuses an edited exe.

## Uninstall

Double-click `Remove fix.bat`. It puts the 7 bytes back and leaves other exe edits alone, like a widescreen patch.

## Compatibility

| AMD driver | Windows version number | Has the code that crashes? |
|---|---|---|
| Adrenalin 26.8.1 (August 2026) | 32.0.31041.1004 | No |
| November 2026 | 32.0.32029.2010 | Yes |
| Adrenalin 26.12.1 (December 2026) | 32.0.32031.5009 | Yes, and it crashes for me |

I've only played on 26.12.1. For the other two, I checked the driver files.

The patcher recognizes the exe from KotOR 3440x1440 Enhanced, which I use, and the KOTOR Editable Executable, which I haven't played on. If it doesn't recognize yours, it won't change it.

<details>
<summary>Mods I tested it with</summary>

- Brotherhood of Shadow: Solomon's Revenge
- KOTOR 1 Community Patch 1.10.0
- Taris Revisited (with the Sith Base add-on), Dantooine Revisited, Ebon Hawk Revisited
- Ultimate Dantooine, Kashyyyk and Korriban High Resolution
- High Quality Skyboxes II
- High Quality Blasters 1.1
- Fen's Bastila, Canderous, Carth, HK-47, Jolee, Juhani, Mission, Zaalbar and Female Player
- KotOR 3440x1440 Enhanced 1.1, HD UI Menu Pack, Pretty Good! Icons for KotOR
- ReShade 6.9.1 with the OTFX preset

</details>

## Known Issues

- I've only tested on my own PC, with saves on the Unknown World.
- Steam's untouched exe may be encrypted, and the patcher will refuse it.
- Leaves, hair or grates could show boxy edges. I haven't spotted any yet.
- KOTOR 2 isn't supported.

If it does or doesn't work for you, [open an issue](https://github.com/EleibelIU/kotor-amd-crash-fix/issues) with your card and driver version.

## How It Works

KOTOR uses an old OpenGL feature called alpha testing to skip the see-through parts of textures. AMD's driver looks for a value called `AlphaTestRef`, doesn't find it, and crashes. The patch switches the game's alpha test from `GL_GREATER` to `GL_ALWAYS`, so the driver skips that code.

```
File offsets:  501E1  5024B  513E0  7AFDB  7AFED  7B043  7B053
Each byte:     B0 -> BC
```

## Legal

This is an unofficial fan mod, and you need your own copy of the game. See [NOTICE](NOTICE.md) for game art and trademarks.
