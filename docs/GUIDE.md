# Guide

How to play with this setup. Everything is done with the 8BitDo M30; no mouse or keyboard is needed.

## Always open Arcade, never RetroArch

Open **Arcade** from the Dock: `install.sh` puts it there and takes RetroArch out of the Dock. It has RetroArch's icon.

Arcade.app sets the display to one pixel per panel pixel, opens RetroArch, and gives the display back when you quit. If you open RetroArch.app directly, the shaders are drawn at the scaled resolution and look blurry. To play, nothing else changes: the menu, the playlists and the games are the same.

## The controller: 8BitDo M30 2.4G, always by cable

- Use the **8BitDo M30 2.4G** connected to the Mac **by USB-C cable**. Do not use the 2.4G receiver.
- By cable this model always works in **X-input mode**: macOS sees it as a generic Xbox controller named "Controller". There is no other mode to choose and no button combination is needed: plug it in and turn it on.
- The profile in `config/autoconfig/8BitDo_M30_2.4G_mfi.cfg` was measured in exactly this mode. A different connection (receiver, Bluetooth model, another mode) can report different buttons, and then the mapping would not match.
- In this mode the M30 sends its D-pad as a left stick. The profile accepts both, so the D-pad works either way. On the controller, **Select + Up** makes the D-pad a real D-pad and **Select + Left** makes it a left stick; both are fine.
- The **Heart** button is taken by macOS and never reaches RetroArch; it is not used. Optional: if pressing it opens the Games app, go to **System Settings → Game Controllers → Controller Shortcuts** and turn off **"Enable controller shortcuts"**.

| M30 | RetroArch (RetroPad) |
|---|---|
| A, B (bottom row, left and middle) | B, A |
| X, Y (top row, left and middle) | Y, X |
| Z (top right), C (bottom right) | R, R2 |
| L, R (shoulders) | L, L2 |
| Start, Select | Start, Select |

## The menu

RetroArch's menu is in Spanish; this guide gives each menu entry in English with the Spanish label you see in *italics*.

- **D-pad** moves, **A** confirms, **B** goes back.
- The left column has three tabs: **Main Menu** (*Menú principal*), with only **Quit RetroArch** (*Cerrar RetroArch*); **Settings** (*Ajustes*); and one tab per system with games, such as **MAME**.
- Press **Left** on the D-pad to reach the left column, **Up/Down** to pick a tab, **Right** or **A** to enter it.
- In a system's list, the gameplay screenshot of the selected game is on the right.

## Hotkeys

There is only one: **Select + Start** pressed together during a game opens the **Quick Menu** (*Menú rápido*). Press it again, or choose **Resume** (*Reanudar*), to go back to the game. Everything else is done from the Quick Menu, so no button combination can do something by accident in the middle of a fight.

## Playing a game

1. Open **Arcade** from the Dock.
2. Pick the system tab (for example **MAME**), choose the game with the D-pad and press **A**. It starts right away: each system already has its core.
3. Arcade games: **Select** inserts a coin, **Start** starts.
4. To leave: **Select + Start**, then **Close Content** (*Cerrar contenido*). You are back in the list.
5. To quit: **Main Menu → Quit RetroArch** (*Menú principal → Cerrar RetroArch*). The display goes back to its normal resolution.

## Saving and loading states

A state saves the exact moment of the game, wherever you are. In the **Quick Menu** (Select + Start):

- **Save State** (*Guardado rápido*) saves to the current slot.
- **Load State** (*Carga rápida*) goes back to it.
- **State Slot** (*Posición de guardado*) picks the slot, from 0 up, to keep several moments of the same game. Left/Right changes it.
- **Undo Load State** (*Deshacer carga rápida*) brings back what you had before loading.

States are kept in `~/RetroArch-Library/states` and survive every `install.sh` run. Arcade high scores and settings MAME saves by itself go to `~/RetroArch-Library/saves`.

## Changing the shader

Every system already has its shader: CRT-Royale with a slot mask (arcade), CRT-Royale with an aperture grille (TV) or the LCD grid (GBA). To try something else during a game:

1. **Select + Start → Shaders**.
2. **Video Shaders** (*Shaders de vídeo*) turns the shader on or off.
3. **Load Preset** (*Cargar preajuste*) opens the shader folders. This setup's presets are in `arcade/`: `crt-royale-flat-slot.slangp`, `crt-royale-flat-aperture.slangp`, `gba-lcd-grid.slangp`, and alternatives in `arcade/candidates/`. RetroArch's own shaders are in `shaders_slang/`.
4. **Resume** (*Reanudar*) to see it in the game.

The change lasts until you close the game: RetroArch does not save it. To change a system's shader for good, set column `shader` of `config/systems.tsv` to a preset in `shaders/` and run `install.sh` again. [docs/shaders.md](shaders.md) compares the options.

## Button layouts

Every layout follows the M30's physical rows: top row **X Y Z**, bottom row **A B C**, shoulders **L R**.

### Arcade (MAME 2010)

| Games | X | Y | Z | A | B | C |
|---|---|---|---|---|---|---|
| Capcom CPS1, CPS2, CPS3 (Street Fighter II, Alpha, III…) | Light punch | Medium punch | Heavy punch | Light kick | Medium kick | Heavy kick |
| Neo Geo (KOF, Samurai Shodown…) | A | C | A+B (dodge) | B | D | C+D (blowback) |
| Every other game | Button 4 | Button 5 | Button 6 | Button 1 | Button 2 | Button 3 |

Select inserts a coin, Start starts. The layout is chosen by the game's MAME driver, so it also applies to Capcom and Neo Geo games you add later.

### Consoles

| System | Layout |
|---|---|
| Genesis, Saturn | 1:1: each M30 button is its namesake (Genesis Mode = Select) |
| SNES | Top row Y X L, bottom row B A R; L and R also on the shoulders |
| PlayStation | Top row □ △ R1, bottom row ✕ ○ R2; shoulders L1 and L2 |
| NES, GBA | B and A on M30 A and B; GBA L and R on the shoulders |
| Master System | 1 and 2 on M30 A and B |
| Atari 2600 | Fire on M30 A |

The layouts are RetroArch remap files in `config/remaps/` (one per system folder) and, for arcade, the MAME controller file `config/mame2010/ctrlr/arcade-m30.cfg`. `install.sh` installs them again every time; a change made in the Quick Menu → Controls is not kept.

## Check that every game starts: `tools/smoke-test.sh`

Run it after copying games and running `install.sh`, with RetroArch closed:

```
tools/smoke-test.sh               # every playlist
tools/smoke-test.sh ARCADE SNES   # only these systems
```

It opens every game in the playlists, one at a time, for about 3 seconds each. Nothing to press: each game closes by itself. The games run in a small muted window, so the screen resolution never changes. 30 games take about 2.5 minutes.

At the end it prints a summary, also saved in `~/RetroArch-Library/logs/smoke-test-<date>.txt`:

- **Start OK:** the game started.
- **Start, but with wrong files:** the game started, but some files in its zip do not match MAME 2010. MAME runs some games with a bad file, for example a sound ROM, and the game can then misbehave.
- **Fail:** the game did not start, with the reason from RetroArch's log.
- **Zips to get:** what to copy into the game's folder.
  - `+ name.zip` is a zip you do not have.
  - `~ replace` is a zip you have, but with missing files or wrong CRCs.

For arcade games, the tool checks each zip against MAME 2010's (0.139) own ROM list. It names exactly what is missing:

- **The parent set of a clone.** For example, `sf2cej.zip` (Japan) can take part of its files from `sf2ce.zip`.
- **The BIOS**, such as `neogeo.zip` for Neo Geo games.
- **A file missing inside a zip**, or a file with the wrong CRC.
- **A zip from another MAME version.** MAME 2010 only runs 0.139 romsets.

The first arcade check downloads MAME 2010's ROM list once (43 MB) into the repository's `build/` folder, which is not in git.

Run it again after copying console games: it covers every system with a playlist.

## Uninstall and install again

To start from scratch without formatting, close RetroArch and run in Terminal, from the repository folder:

```sh
tools/uninstall.sh
```

It lists what it will remove and what it keeps, and asks once: type `yes`. Your games in `~/ROMs` are never touched. Your BIOS, saves, states and screenshots are copied to `~/RetroArch-Backup/<date>` first. Run `./install.sh` to install again: it puts that copy back. To see the list without removing anything, run `tools/uninstall.sh --dry-run`.

## When a MAME game does not start

MAME 2010 is MAME **0.139**, and it only runs romsets made for that version. A game that does not start almost always has a missing or wrong file. To find out which:

1. Close RetroArch and run `tools/smoke-test.sh ARCADE` (see above). It names the zip to get or replace.
2. Typical answers:
   - **needs parent.zip (parent set)**: the game is a clone (for example `sf2cej.zip`, the Japanese version of `sf2ce.zip`) and part of its files are in the parent's zip. Copy the parent's zip to `~/ROMs/ARCADE`; it does not need to appear in the list.
   - **needs neogeo.zip (BIOS)**: Neo Geo games need `neogeo.zip` in `~/ROMs/ARCADE`, unless their own zip already includes the BIOS files.
   - **missing a file, or wrong CRC**: the zip is incomplete or damaged. Get a 0.139 copy of that zip.
   - **probably from another MAME version**: the zip was made for an older or newer MAME. Get the 0.139 set.
3. Run `install.sh` again: the game appears in the list and a missing screenshot is downloaded.

A zip that is not a MAME 0.139 set at all (for example `sfzch.zip`, added to MAME after 0.139) is left out of the list; the install summary names it.
