# retroarch-arcade-mac

One script that installs and configures RetroArch on an Apple Silicon Mac so it looks and plays like an arcade: MAME-only arcade, a flat CRT shader at the panel's native resolution, original aspect ratios, the 8BitDo M30 for everything, and a minimal menu.

Built for a MacBook Air M4 13" on macOS Tahoe and meant to be run again after every reinstall.

How to play (controller, menu, states, shaders, games that do not start): **[docs/GUIDE.md](docs/GUIDE.md)**.

## Requirements

- A Mac with Apple Silicon (arm64) and macOS; built and tested on a MacBook Air M4 13" with macOS Tahoe.
- An internet connection during the install (RetroArch, cores, launcher and screenshots are downloaded).
- An administrator account: `install.sh` asks for the password once. A Standard account is rejected before anything changes.
- The 8BitDo M30 2.4G, connected by USB-C cable.
- Nothing else: no Xcode, Command Line Tools, Homebrew or Python. Everything `install.sh` and `tools/smoke-test.sh` use ships with macOS.

## After reinstalling macOS

1. Copy your games back to `~/ROMs/<SYSTEM>` and your BIOS files to `~/RetroArch-Library/system` (see below).
2. Download this repository and run the installer. In Terminal:

   ```sh
   curl -L https://github.com/mbarradev-debug/retroarch-arcade-mac/archive/refs/heads/main.zip -o ~/Downloads/retroarch-arcade-mac.zip
   cd ~/Downloads && unzip -o retroarch-arcade-mac.zip && cd retroarch-arcade-mac-main
   ./install.sh
   ```

   With git installed, `git clone https://github.com/mbarradev-debug/retroarch-arcade-mac.git` works too. On a fresh Mac, `git` asks to install the Command Line Tools first, which `curl` avoids.
3. Read the summary at the end: it lists what is installed and what is missing (BIOS files, `neogeo.zip`, games that are not MAME 2010 sets).
4. Optional: `tools/verify.sh` checks that everything is set up as expected (Dock, resolution, shaders, controller, layouts, cores, playlists, screenshots, no history), and `tools/smoke-test.sh` opens every game for a few seconds and tells you which ones do not start and why.
5. Open **Arcade** from the Dock.

`install.sh` asks for your password once and nothing else. It is safe to run again at any time: run it again after adding games, so they show up in the menu.

## Where to copy games and BIOS

| What | Where |
|---|---|
| Arcade games: MAME **0.139** romsets (`.zip`), with the parent sets of clones and the BIOS sets (`neogeo.zip`) in the same folder | `~/ROMs/ARCADE` |
| Console games | `~/ROMs/<SYSTEM>`: `ATARI2600`, `GBA`, `GENESIS`, `MASTERSYSTEM`, `NES`, `PSX`, `SATURN`, `SNES` |
| Console BIOS files | `~/RetroArch-Library/system`, file names exactly as in [`config/bios.tsv`](config/bios.tsv) |

The installer checks the BIOS by MD5. PSX needs `scph5500.bin` (JP), `scph5501.bin` (US) or `scph5502.bin` (EU) for games of that region; Saturn needs `sega_101.bin` (JP) or `mpr-17933.bin` (US/EU). The other BIOS files are optional. File extensions accepted per system are in column `extensions` of [`config/systems.tsv`](config/systems.tsv); multi-disc games can use an `.m3u`.

## Fixed paths

| Path | Content |
|---|---|
| `~/ROMs/<SYSTEM>` | Your games, one uppercase folder per system. The scripts never delete or change anything here. |
| `~/RetroArch-Library` | RetroArch config, BIOS (`system/`), saves, states, screenshots, thumbnails and logs. |
| `~/RetroArch-Backup/<date>` | Copies of your BIOS, saves, states and screenshots made by `tools/uninstall.sh`. Never deleted by the scripts. |

## What install.sh removes

Every run starts clean. `install.sh` quits RetroArch if it is open and removes:

- `~/Documents/RetroArch` and `~/Library/Application Support/RetroArch`
- RetroArch's preferences, caches and saved window state in `~/Library`
- Launchers of earlier setups: `/Applications/RetroArch Arcade.app`, `/Applications/RetroArch CRT.app`
- Everything in `~/RetroArch-Library` except `system/` (BIOS), `saves/`, `states/`, `screenshots/`, `logs/`, `backup/`, `cores/` and `thumbnails/`

Nothing inside `~/ROMs` is ever removed or changed; missing system folders are created.

## Uninstall

`tools/uninstall.sh` removes everything `install.sh` installs, as if it had never been installed:

- `/Applications/RetroArch.app` and `/Applications/Arcade.app` (and launchers of earlier setups)
- `~/RetroArch-Library`: configuration, cores, playlists, screenshots for the menu, logs
- `~/Library/Application Support/RetroArch` (shaders, the M30 profile, assets) and `~/Documents/RetroArch`
- RetroArch's and Arcade's preferences, caches and saved window state in `~/Library`
- Arcade and RetroArch from the Dock

It shows that list and asks once (type `yes`). Before removing anything it copies your BIOS (`system/`), `saves/`, `states/`, `screenshots/` and `backup/` to `~/RetroArch-Backup/<date>` and checks the copy; the next `install.sh` restores the newest backup without overwriting files (step `15-restore`). It never touches `~/ROMs`, the backups, RetroArch's iCloud Drive folder (macOS manages it, and removing it would sync to iCloud), Homebrew, other apps or other user accounts.

```sh
tools/uninstall.sh --dry-run   # only show what it would remove
tools/uninstall.sh             # remove, after one confirmation
./install.sh                   # install again: restores the backup
```

## Playing: open Arcade.app

Always open **Arcade** (`/Applications/Arcade.app`, RetroArch's icon), never RetroArch.app. `install.sh` puts Arcade in the Dock and takes RetroArch.app out of it (`steps/55-dock.sh`).

The MacBook Air panel is 2560 × 1664 pixels, but macOS runs it in a scaled mode (for example 1710 × 1112 points, drawn at 3420 × 2224 and shrunk to fit). That resampling smears CRT scanlines and the phosphor mask. Arcade.app switches the built-in display to 1280 × 832 HiDPI, which is exactly 2560 × 1664 pixels, opens RetroArch, and gives the display back when RetroArch quits. RetroArch then renders at **2560 × 1606**: the full panel width and the full height below the notch.

The switch is made with `kCGConfigureForAppOnly`, so macOS restores your mode whenever the launcher ends: normal quit, crash, force quit or logout. It is never saved. If RetroArch is already open, Arcade.app just brings it to the front. Log: `~/RetroArch-Library/logs/arcade-launcher.log`.

The launcher's source is in `launcher/`; `tools/build-launcher.sh` builds it and the result is published as a [GitHub Release](https://github.com/mbarradev-debug/retroarch-arcade-mac/releases) asset that `install.sh` downloads and checks by SHA-256.

## Picture size

Every game keeps its original shape. Console games fill the full screen height (1606 pixels below the notch), with black bars only at the sides; their scaling is not integer.

Arcade games use **integer scaling on the vertical axis**: the height is the largest whole multiple of the game's lines that fits, so every scanline has the same height. A CPS1/2/3 game (224 lines) is drawn 7 × = 1568 lines tall, which leaves a thin black band at the top and bottom. The width follows MAME's aspect.

| Systems | Aspect | On screen |
|---|---|---|
| ARCADE | From MAME: 4:3 horizontal, 3:4 vertical | 2093 × 1568 for a 224-line game; vertical games are as tall as a whole multiple allows |
| SNES, NES, GENESIS, MASTERSYSTEM, PSX, SATURN, ATARI2600 | 4:3 | 2141 × 1606 |
| GBA | 3:2 | 2409 × 1606 |

The aspect comes from column `aspect` of `config/systems.tsv`. `steps/45-aspect.sh` writes it as a RetroArch content-directory override (`~/RetroArch-Library/config/<core>/<SYSTEM>.cfg`), which applies only to games in `~/ROMs/<SYSTEM>`. Extra keys for one system go in `config/overrides/<core>/<SYSTEM>.cfg`: ARCADE uses it for the integer scaling, a frame delay of 8 ms (input is read later in the frame, so less lag) and a 48 ms audio buffer. Measurements: [docs/shaders.md](docs/shaders.md).

## Shader

Arcade games use **CRT-Royale**, flat, with a **slot mask**, the mask of the monitors in Japanese arcade cabinets. TV systems use CRT-Royale, flat, with an aperture grille mask (Trinitron style), scanlines and raised brightness so the mask does not dull the picture. Both run far above 60 fps on the M4. GBA has no CRT: it uses a light LCD grid that imitates the handheld's screen. Comparison and measurements: [docs/shaders.md](docs/shaders.md).

The preset per system is column `shader` of `config/systems.tsv`; `steps/60-shaders.sh` writes it as a content-directory preset.

## Controller

The 8BitDo M30 2.4G, always **by USB-C cable** (no receiver), where it works as a generic Xbox (X-input) controller. Its profile was measured button by button (`tools/m30-probe.swift`) and replaces RetroArch's generic one. **Select + Start** opens the menu. Details and the button table: [docs/GUIDE.md](docs/GUIDE.md).

## Menu

The menu driver is **Ozone**: a sidebar with one tab per system playlist plus Settings, a clean list, and one gameplay screenshot beside it. XMB scrolls sideways and is busier; RGUI is a low-resolution menu that looks rough on a Retina panel.

Everything that is not used is hidden: History, Favorites, Images, Music, Video, Netplay, Explore, Import Content, Load Core, Load Content, Online Updater, Information, Configuration, Help and Restart. RetroArch keeps no history (`history_list_enable = false`) and no play-time logs.

The configuration is [`config/retroarch.cfg`](config/retroarch.cfg); only the keys listed there are set. It is installed to `~/RetroArch-Library/config/retroarch.cfg` (RetroArch's own `config` folder is a link to it) and RetroArch does not rewrite it on exit: change the file in the repository and run `install.sh` again.

RetroArch creates an empty `~/Documents/RetroArch/playlists/builtin` folder at every start, before reading its configuration. Nothing is written there, and `install.sh` removes it.

## Screenshots

Each game shows a gameplay screenshot (Named_Snaps) beside the list. `steps/85-thumbnails.sh` downloads them from the [libretro-thumbnails](https://github.com/libretro-thumbnails) repositories, only for the games in the playlists, MAME first. When MAME 0.139 and current MAME name a game differently, it uses the same title written differently, preferring the same region; bootlegs and hacks are never used. Images are kept between runs, so a re-run downloads only new ones; games with no screenshot are listed in the summary.

## Systems

Systems are listed in [`config/systems.tsv`](config/systems.tsv), one row each. To add a system, add a row and run `install.sh` again.

## Cores

| System | Core | Why |
|---|---|---|
| ARCADE | MAME 2010 (`mame2010`) | MAME 0.139, the same version as the romset (0.139u1). See below. |
| SNES | bsnes | Near cycle-exact accuracy; full speed on Apple Silicon. |
| NES | Mesen | The most accurate NES core. |
| GENESIS, MASTERSYSTEM | Genesis Plus GX | The most accurate maintained core covering both systems. |
| SATURN | Beetle Saturn | Mednafen's Saturn emulation, the most faithful available. |
| PSX | Beetle PSX HW | Mednafen accuracy; run at 1x internal resolution for the CRT shader. |
| GBA | mGBA | Accurate and light. |
| ATARI2600 | Stella | The reference Atari 2600 emulator. |

Cores are installed to `~/RetroArch-Library/cores` and kept between runs. The console cores are the libretro buildbot's arm64 builds of 2026-12-17, pinned in this repository's [`cores-2026-12-17`](https://github.com/mbarradev-debug/retroarch-arcade-mac/releases/tag/cores-2026-12-17) release and checked by SHA-256 ([`config/cores.tsv`](config/cores.tsv)), so every reinstall gets exactly the same builds. The buildbot itself only serves nightly builds that change every day; `RA_UPDATE_CORES=1 ./install.sh` installs those instead.

### Arcade rule: MAME 2010 only

Every game in `~/ROMs/ARCADE`, CPS1, CPS2 and CPS3 included, runs with MAME 2010 and nothing else. No FinalBurn Neo, MAME 2003 or other arcade core is installed, even if a game would run there.

MAME romsets are tied to a MAME version: file names and CRCs change between releases. The romset here is **0.139u1**, and MAME 2010 is the only libretro MAME core built from **0.139**. MAME 2015 (0.160), MAME 2016 (0.174) and current MAME expect newer sets (for example, CPS3 sets use `simm*` files from 0.142 on), and MAME 2003 (0.78) expects older ones.

MAME 2010 is **not** taken from the buildbot: that build has two crashes that are still open upstream (on quit with a game loaded, and in CPS1/CPS2 games, [libretro/mame2010-libretro#177](https://github.com/libretro/mame2010-libretro/issues/177)), and Neo Geo games click when they start (new sound buffers are not zeroed). `tools/build-mame2010.sh` builds it from upstream commit `5e05495` with the fixes in `patches/mame2010/`, and the result is published as a [GitHub Release](https://github.com/mbarradev-debug/retroarch-arcade-mac/releases) asset. `install.sh` downloads that asset and checks its SHA-256, so a freshly installed Mac needs no compiler.

## Layout

| Path | Content |
|---|---|
| `install.sh` | Entry point: runs every step in `steps/` in order |
| `lib/common.sh` | Shared helpers: logging, sudo, summary, `systems.tsv` access |
| `steps/` | One file per install step, run in file-name order |
| `config/` | Data the steps read |
| `shaders/` | Shader presets (only parameters over RetroArch's own shaders) |
| `docs/` | Design notes and measurements |
| `launcher/` | Source of Arcade.app (Swift) |
| `patches/` | Source patches for cores built here (MAME 2010) |
| `tools/` | Tools not run by `install.sh`: `verify.sh` (is everything set up?), `smoke-test.sh` (does every game start?), `uninstall.sh` (remove the setup, keeping a backup of your data), `clean-test.sh` (install test in a new macOS account) and maintainer tools |

## What this repository never contains

ROMs, BIOS files, disc images, saves or states. Bring your own legally obtained files.

## License

[MIT](LICENSE)
