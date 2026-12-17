# Shader choice

Chosen: **CRT-Royale, flat, aperture grille** (`shaders/crt-royale-flat-aperture.slangp`) for every TV and arcade system. GBA uses a light LCD grid (`shaders/gba-lcd-grid.slangp`) instead of a CRT.

## Candidates

All flat (no curvature), with scanlines and an aperture grille (Trinitron-style) mask, brightness and saturation raised to make up for the mask. Presets in `shaders/candidates/`.

| Preset | Base | Mask |
|---|---|---|
| `guest-trinitron` | crt-guest-advanced | `shadowMask = 6`, Trinitron, ~3.5 px |
| `guest-rgbx` | crt-guest-advanced | `shadowMask = 10`, RGBX, ~4.5 px |
| `royale-aperture` | CRT-Royale | `mask_type = 0`, aperture grille, 3 px triads |

## Measurements

MacBook Air M4, RetroArch 1.22.2, Vulkan (MoltenVK 1.3.0), output 2560 × 1606 through Arcade.app, MAME 2010 running Street Fighter II' Hyper Fighting (CPS1, 384 × 224). `tools/bench-shader.sh` runs with vsync and audio off and times 600 vs 6000 frames to cancel start-up time; it checks the log that all shader passes compiled.

| Preset | fps (run 1) | fps (run 2) | Brightness vs no shader |
|---|---|---|---|
| none | 279 | 265 | 100 % |
| guest-trinitron | 252 | 258 | 90 % |
| guest-rgbx | 242 | 247 | 86 % |
| royale-aperture | 261 | 269 | 95 % |

Even with no shader RetroArch tops out at about 270 fps (macOS presentation limit), so the GPU cost of each preset is hidden under that cap. Every preset keeps at least 240 fps, so each costs at most about 4 ms of the 16.7 ms frame budget at 60 Hz. All of them hold 60 fps with more than four times headroom. Hard GPU sync, which would expose the GPU time, only exists for OpenGL.

Brightness is the mean of a downscaled screenshot of the same frame (frame 5400). The guest presets needed `brightboost 2.4`, `brightboost1 1.5`, `post_br 1.3` and `maskstr 0.5` to get there.

## Decision

The owner compared the three live on the M30 setup and chose `royale-aperture` with no changes.

## Changing the shader

- For one system: set column `shader` of `config/systems.tsv` to another preset in `shaders/` (or `none`) and run `install.sh`.
- To try a preset live: `tools/try-shader.sh <name> [game.zip]`.
- To measure one: `tools/bench-shader.sh <preset> <core.dylib> <game>`.
