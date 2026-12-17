# retroarch-arcade-mac

One script that installs and configures RetroArch on an Apple Silicon Mac so it looks and plays like an arcade: MAME-only arcade, a flat CRT shader at the panel's native resolution, original aspect ratios, the 8BitDo M30 for everything, and a minimal menu.

Built for a MacBook Air M4 13" on macOS Tahoe and meant to be run again after every reinstall.

> **Status: in progress.** See the Linear project for what is done and what is next. The full guide lands in `docs/GUIDE.md`.

## Quick start

```sh
git clone https://github.com/mbarradev-debug/retroarch-arcade-mac.git
cd retroarch-arcade-mac
./install.sh
```

`install.sh` asks for your password once and nothing else. It is safe to run again at any time.

## Fixed paths

| Path | Content |
|---|---|
| `~/ROMs/<SYSTEM>` | Your games, one uppercase folder per system. The scripts never delete or change anything here. |
| `~/RetroArch-Library` | RetroArch config, BIOS (`system/`), saves, states, screenshots, thumbnails and logs. |

## What install.sh removes

Every run starts clean. `install.sh` quits RetroArch if it is open and removes:

- `~/Documents/RetroArch` and `~/Library/Application Support/RetroArch`
- RetroArch's preferences, caches and saved window state in `~/Library`
- Launchers of earlier setups: `/Applications/RetroArch Arcade.app`, `/Applications/RetroArch CRT.app`
- Everything in `~/RetroArch-Library` except `system/` (BIOS), `saves/`, `states/`, `screenshots/`, `logs/` and `backup/`

Nothing inside `~/ROMs` is ever removed or changed; missing system folders are created.

## Systems

Systems are listed in [`config/systems.tsv`](config/systems.tsv), one row each. To add a system, add a row and run `install.sh` again.

## Layout

| Path | Content |
|---|---|
| `install.sh` | Entry point: runs every step in `steps/` in order |
| `lib/common.sh` | Shared helpers: logging, sudo, summary, `systems.tsv` access |
| `steps/` | One file per install step, run in file-name order |
| `config/` | Data the steps read |

## What this repository never contains

ROMs, BIOS files, disc images, saves or states. Bring your own legally obtained files.

## License

[MIT](LICENSE)
