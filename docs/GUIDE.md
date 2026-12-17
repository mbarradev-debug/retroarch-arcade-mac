# Guide

How to play with this setup. Everything is done with the 8BitDo M30; no mouse or keyboard is needed.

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
| Z (top right), C (bottom right) | L, R |
| L, R (shoulders) | L2, R2 |
| Start, Select | Start, Select |

## Hotkeys

| Press | Does |
|---|---|
| **Select + Start** together, during a game | Opens the menu (Quick Menu) |
| Select + Start again | Back to the game |

In the menu: **A** confirms, **B** goes back, the D-pad moves.

To leave a game: Select + Start, then **Close Content**.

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
