<p align="center">
  <a href="https://shao.fun/voxpool">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/images/voxpool-dark.svg">
      <img src="docs/images/voxpool.svg" width="180" alt="VOXPOOL">
    </picture>
  </a>
</p>

<h1 align="center">Poolrooms for Shadertoy</h1>

<p align="center">Swim through sunlit colonnades, past stained glass and into a tiled pool.</p>

<p align="center">
  <strong><a href="https://shao.fun/voxpool">Explore VOXPOOL on WebGPU ↗</a></strong>
  · <a href="#run-in-shadertoy">Run in Shadertoy</a>
  · <a href="README.zh-CN.md">简体中文</a>
</p>

[![Sunlight crosses a white-tiled colonnade and an aqua pool](docs/images/poolrooms-webgpu.webp)](https://shao.fun/voxpool)

<p align="center"><sub>Poolrooms · 4K offline render from the original VOXPOOL WebGPU edition</sub></p>

## Nine maps in VOXPOOL

Swim through nine maps in [the original VOXPOOL](https://shao.fun/voxpool), build with voxel materials, and share your worlds as image cards.

<table>
  <tr>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-pool"><img src="docs/images/maps/pool.webp" width="100%" alt="Sunlight crosses a white-tiled colonnade and an aqua pool"></a><br>Poolrooms</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-tide"><img src="docs/images/maps/tide.webp" width="100%" alt="A long pool beneath a stepped white vault"></a><br>Tidal Vault</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-oculus"><img src="docs/images/maps/oculus.webp" width="100%" alt="A ring of skylights opens above a shallow blue pool"></a><br>Oculus</td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-ember"><img src="docs/images/maps/ember.webp" width="100%" alt="Terracotta walls and white stairs frame a cross-shaped pool"></a><br>Ember Court</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-aeropolis"><img src="docs/images/maps/aeropolis.webp" width="100%" alt="White arches and a blue waterway among clouds"></a><br>Aeropolis</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-reverie"><img src="docs/images/maps/reverie.webp" width="100%" alt="Magenta and cyan glass colour a tiled arcade and its pool"></a><br>Reverie</td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-prism"><img src="docs/images/maps/prism.webp" width="100%" alt="Glass and a mirrored platform stand beside islands in shallow water"></a><br>Prism Atrium</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-backrooms"><img src="docs/images/maps/backrooms.webp" width="100%" alt="A yellow wallpapered passage under a row of ceiling lights"></a><br>Backrooms</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-cornell"><img src="docs/images/maps/cornell.webp" width="100%" alt="Red and green walls frame a pool that reflects light onto the back wall"></a><br>Cornell Box</td>
  </tr>
</table>

## Run in Shadertoy

The Shadertoy port opens with a 114-second camera tour. Move, look, or click to take over. Three feedback buffers render procedural tiles, volumetric clouds, and water optics. The music box plays on the GPU. See the [rendering notes](docs/rendering.md) and [editable MIDI score](music/README.md).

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

## Shadertoy screenshots

| Underwater mosaic passage                                                                        | Stained glass                                                                                        |
| ------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------- |
| ![Blue mosaic tiles and caustics seen from below the water surface](docs/images/underwater.webp) | ![Colored sunlight from stained glass crossing a shallow tiled pool](docs/images/stained-glass.webp) |

[View the entrance corridor](docs/images/corridor.webp) · [View the pool surface](docs/images/pool.webp)

## Compatibility

Use a WebGL 2 browser with renderable `RGBA32F` targets (`EXT_color_buffer_float`). If `OES_texture_float_linear` is unavailable, set all buffer inputs to **Nearest / Clamp** to use shader-side interpolation. Shadertoy controls the buffer dimensions and formats.

The three double-buffered targets use about **190 MiB at 1080p** or **759 MiB at 4K** before browser overhead. Try 640×360 on a memory-constrained device. If the viewport becomes too small for the voxel atlas, the view falls back to a procedural sky until it is enlarged.

The full pipeline was checked on Windows with physical Intel Iris Xe and NVIDIA RTX 4070 Laptop GPUs. Intel D3D11, OpenGL, and Vulkan and NVIDIA D3D11 and Vulkan were exercised. D3D11 cold compilation can take longer than on Vulkan or OpenGL. See the [validation notes](docs/rendering.md#validation) for test conditions and measured timings.

## VOXPOOL poster

<p align="center">
  <a href="https://shao.fun/voxpool/#poster-title"><img src="docs/images/voxpool-poster.webp" width="340" alt="VOXPOOL poster with a skylight and water caustics reflected onto the tiled wall"></a>
</p>

<p align="center"><sub>The poster was rendered in VOXPOOL at 4096 × 6144, with sunlight reflected by the water onto the tiled wall.</sub></p>

## Contributing and license

See [Contributing](CONTRIBUTING.md) for setup, validation, and the information to include with a rendering report. [Security](SECURITY.md) has the private reporting channel.

The shaders and documentation in this standalone project are licensed under the [GNU General Public License, version 3 only](LICENSE), `GPL-3.0-only`. FastAtmosphere and GT7 tone mapping retain their MIT notices. See [third-party notices](THIRD_PARTY_NOTICES.md) for shader and artwork credits.
