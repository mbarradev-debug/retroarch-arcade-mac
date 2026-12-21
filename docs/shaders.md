# Shader choice

- **Arcade:** CRT-Royale, flat, **slot mask** (`shaders/crt-royale-flat-slot.slangp`), with vertical integer scaling, a frame delay of 8 ms and a 48 ms audio buffer. Chosen in DBO-1417, see [Arcade (DBO-1417)](#arcade-dbo-1417).
- **TV systems:** CRT-Royale, flat, aperture grille (`shaders/crt-royale-flat-aperture.slangp`). Chosen in DBO-1404, see below.
- **GBA:** a light LCD grid (`shaders/gba-lcd-grid.slangp`) instead of a CRT.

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

## Arcade (DBO-1417)

The owner compared these on the real Mac, switching between them during a game:

- Mega Bezel and koko-aio with a cabinet bezel: rejected. The bezel made the game too small, and the glow blurred the text.
- crt-guest-advanced, mame_hlsl and crt-hyllian, flat, full height: not chosen.
- **CRT-Royale, flat, slot mask, with vertical integer scaling** (the setup of the earlier `retroarch-macos-setup` project): chosen.

The slot mask has the RGB stripes of an aperture grille, cut every few lines by thin black bridges, like the monitors of Japanese arcade cabinets. Only `geom_mode_runtime = 0` (flat) and `mask_type = 1` (slot) are set. Every other value is Royale's default.

The display mode stays 1280 × 832 HiDPI, which is 2560 × 1664 pixels, 1:1 with the panel. A larger scaled mode would be drawn bigger and shrunk by macOS, which blurs the mask.

ARCADE extras, in `config/overrides/MAME 2010/ARCADE.cfg`:

| Setting | Value | Why |
|---|---|---|
| `video_scale_integer` (vertical axis only) | true | A 224-line game is 7 × = 1568 lines tall (2093 × 1568), so every scanline has the same height |
| `video_frame_delay` | 8 (auto off) | Input is read and the frame computed 8 ms after vblank: less input lag |
| `audio_latency` | 48 | Sound closer to the picture than macOS's default of 64 ms |

Measured on the MacBook Air M4, RetroArch 1.22.2, Vulkan, Street Fighter II' Hyper Fighting (`sf2hfj`):

| Check | Result |
|---|---|
| Frame time, vsync off, frame delay 8 ms (`tools/bench-shader.sh`, 2 runs) | 13.1 ms with Royale, 11.9 ms with no shader: Royale costs about 1.2 ms |
| Headroom | about 3.6 ms of the 16.7 ms frame left after the 8 ms delay |
| 5 minutes with vsync and audio on | 18,000 frames in 299.4 s (60.1 fps) |
| RetroArch frame statistics (2,048 frames, 2 runs each) | delay 0: 60.00 Hz, 2.2 % deviation. Delay 8: 60.00 Hz, 3.1 to 3.2 % deviation. No dropped frames |

## Changing the shader

- For one system: set column `shader` of `config/systems.tsv` to another preset in `shaders/` (or `none`) and run `install.sh`.
- To try a preset live: `tools/try-shader.sh <name> [game.zip]`.
- To measure one: `tools/bench-shader.sh <preset> <core.dylib> <game>`.
