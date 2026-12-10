# Poolrooms for Shadertoy

[简体中文](README.zh-CN.md) · [Rendering notes](docs/rendering.md) · [GPLv3](LICENSE)

![Sunlit tiled colonnade and a rippling shallow pool](docs/images/colonnade.webp)

An explorable voxel scene from VOXPOOL, with sunlit tiled corridors, stained glass, and pools you can enter and swim through. A 114-second camera tour starts on load. Move, look, or click to take over from its current position.

The scene runs in Shadertoy with three feedback buffers, procedural materials, volumetric clouds, and a GPU-synthesized music-box soundtrack. All shader inputs are built into Shadertoy. The [editable MIDI score](music/README.md) is included for contributors.

## Run in Shadertoy

1. Open [a new shader](https://www.shadertoy.com/new). Add **Common**, **Buffer A**, **Buffer B**, and **Buffer C**. Add **Sound** for music.
2. Paste each entire source file into its tab and wire the inputs as shown below.
3. Compile, reset the playback time, and play. To hear the soundtrack, enable the speaker and reset playback once more.

| Tab      | Source                         | iChannel0 | iChannel1 | iChannel2 | iChannel3 |
| -------- | ------------------------------ | --------- | --------- | --------- | --------- |
| Common   | [common.glsl](common.glsl)     |           |           |           |           |
| Buffer A | [buffer-a.glsl](buffer-a.glsl) | Buffer A  | Keyboard  | Buffer C  | Buffer B  |
| Buffer B | [buffer-b.glsl](buffer-b.glsl) | Buffer A  | Buffer B  |           |           |
| Buffer C | [buffer-c.glsl](buffer-c.glsl) | Buffer A  | Buffer B  | Buffer C  |           |
| Image    | [image.glsl](image.glsl)       | Buffer C  | Buffer B  |           |           |
| Sound    | [sound.glsl](sound.glsl)       |           |           |           |           |

Use **Linear / Clamp** for buffer inputs and **Nearest / Clamp** for the keyboard. Set **VFlip** to off and leave blank inputs disconnected. When updating an existing shader, replace every tab together and reset playback. Remove Buffer D if upgrading from an older four-buffer setup.

## Controls

| Action           | Input                                                                                             |
| ---------------- | ------------------------------------------------------------------------------------------------- |
| Move             | `WASD` or arrow keys                                                                              |
| Look             | Drag with the left mouse button or use `IJKL`                                                     |
| Sprint           | `Shift`                                                                                           |
| Crouch or dive   | Hold `Q`, `C`, or `Ctrl`                                                                          |
| Jump or swim up  | Hold `Space` or `E` to charge a jump and release to jump. Hold either key to rise while swimming. |
| Restart the tour | `R`                                                                                               |

Move toward a pool edge to climb out. If a key remains held after switching tabs, focus the preview, press `R`, then release and press the affected key again.

## Gallery

| Underwater mosaic passage                                                                        | Stained glass                                                                                        |
| ------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------- |
| ![Blue mosaic tiles and caustics seen from below the water surface](docs/images/underwater.webp) | ![Colored sunlight from stained glass crossing a shallow tiled pool](docs/images/stained-glass.webp) |

[View the entrance corridor](docs/images/corridor.webp) · [View the pool surface](docs/images/pool.webp)

## Compatibility

Use a WebGL 2 browser with renderable `RGBA32F` targets (`EXT_color_buffer_float`). If `OES_texture_float_linear` is unavailable, set all buffer inputs to **Nearest / Clamp** to use shader-side interpolation. Shadertoy controls the buffer dimensions and formats.

The three double-buffered targets use about **190 MiB at 1080p** or **759 MiB at 4K** before browser overhead. Try 640×360 on a memory-constrained device. If the viewport becomes too small for the voxel atlas, the view falls back to a procedural sky until it is enlarged.

The full pipeline was checked on Windows with physical Intel Iris Xe and NVIDIA RTX 4070 Laptop GPUs. Intel D3D11, OpenGL, and Vulkan and NVIDIA D3D11 and Vulkan were exercised. D3D11 cold compilation can take longer than on Vulkan or OpenGL. See the [validation notes](docs/rendering.md#validation) for test conditions and measured timings.

## Contributing and license

See [Contributing](CONTRIBUTING.md) for setup, validation, and the information to include with a rendering report. [Security](SECURITY.md) has the private reporting channel.

Original material in this standalone project is licensed under the [GNU General Public License, version 3 only](LICENSE), `GPL-3.0-only`. FastAtmosphere and GT7 tone mapping retain their MIT notices. See [third-party notices](THIRD_PARTY_NOTICES.md) for credits and source references.
