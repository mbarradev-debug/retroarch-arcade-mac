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
