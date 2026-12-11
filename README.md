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
  <a href="https://github.com/HK-SHAO/PoolroomShadertoy/actions/workflows/validate.yml"><img src="https://github.com/HK-SHAO/PoolroomShadertoy/actions/workflows/validate.yml/badge.svg" alt="Validate shaders"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--only-blue" alt="License: GPL-3.0-only"></a>
</p>

<p align="center">
  <strong><a href="https://www.shadertoy.com/view/7fjcW3">Explore on Shadertoy ↗</a></strong>
  · <a href="#run-in-shadertoy">Import from source</a>
  · <a href="https://shao.fun/voxpool">Original VOXPOOL ↗</a>
  · <a href="README.zh-CN.md">简体中文</a>
</p>

[![Sunlight crosses a white-tiled colonnade and an aqua pool](docs/images/poolrooms-webgpu.webp)](https://shao.fun/voxpool)

<p align="center"><sub>Poolrooms in the original VOXPOOL WebGPU renderer</sub></p>

This is a Shadertoy port of the Poolrooms map from [VOXPOOL](https://shao.fun/voxpool). Three feedback buffers voxelize the scene and render procedural tiles, volumetric clouds, and water optics in real time, and a Sound pass plays Erik Satie’s _Gymnopédie No. 1_ on a music box. The loading ring fades after the scene is ready, then a 57-second camera tour begins. Move, look, or click to take over.

## Run in Shadertoy

[Open the published shader](https://www.shadertoy.com/view/7fjcW3) to explore the scene.

1. Open [a new shader](https://www.shadertoy.com/new) and add the **Common**, **Buffer A**, **Buffer B**, and **Buffer C** tabs.
2. Paste each source file into its tab and set the inputs as listed below.
3. Compile and reset the playback time. To hear the soundtrack, enable the speaker and reset once more.

| Tab      | Source                         | iChannel0 | iChannel1 | iChannel2 | iChannel3 |
| -------- | ------------------------------ | --------- | --------- | --------- | --------- |
| Common   | [common.glsl](common.glsl)     |           |           |           |           |
| Buffer A | [buffer-a.glsl](buffer-a.glsl) | Buffer A  | Keyboard  | Buffer C  | Buffer B  |
| Buffer B | [buffer-b.glsl](buffer-b.glsl) | Buffer A  | Buffer B  |           |           |
| Buffer C | [buffer-c.glsl](buffer-c.glsl) | Buffer A  | Buffer B  | Buffer C  |           |
| Image    | [image.glsl](image.glsl)       | Buffer C  | Buffer B  |           |           |
| Sound    | [sound.glsl](sound.glsl)       |           |           |           |           |

Turn **VFlip** off for every input. The keyboard uses **Nearest / Clamp** and every buffer input uses **Linear / Clamp**. When you update an existing shader, replace all tabs at once and reset playback, because tabs from different revisions may disagree on the buffer layout and render garbage.

## Controls

| Action          | Input                                                                      |
| --------------- | -------------------------------------------------------------------------- |
| Move            | `WASD` or arrow keys                                                       |
| Look            | Drag with the left mouse button, or `IJKL`                                 |
| Sprint          | `Shift`                                                                    |
| Crouch or dive  | Hold `Q`, `C`, or `Ctrl`                                                   |
| Jump or swim up | Hold `Space` or `E` to charge a jump and release it; hold to rise in water |
| Restart tour    | `R`                                                                        |

Walk into a pool edge to climb out. If a key seems stuck after switching tabs, click the preview, press `R`, and press the key again.

| Underwater mosaic passage                                                                        | Stained glass                                                                                        |
| ------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------- |
| ![Blue mosaic tiles and caustics seen from below the water surface](docs/images/underwater.webp) | ![Colored sunlight from stained glass crossing a shallow tiled pool](docs/images/stained-glass.webp) |

## Requirements

The shader needs WebGL 2 with renderable `RGBA32F` targets (`EXT_color_buffer_float`). Browsers without `OES_texture_float_linear` can still run it if every buffer input is set to **Nearest / Clamp**, since the shader then interpolates by itself.

The three double-buffered targets take about 190 MiB at 1080p and 759 MiB at 4K. On a low-memory device, start with a 640×360 viewport. A viewport too small to hold the voxel atlas shows only the sky until you enlarge it.

On ANGLE D3D11, which Chrome and Edge use by default on Windows, the first compile can take close to a minute on integrated GPUs. The [rendering notes](docs/rendering.md) cover the pass layout, tested hardware, and frame timings.

## The original VOXPOOL

[VOXPOOL](https://shao.fun/voxpool) runs on WebGPU and has nine maps to swim through. You can also build with voxel materials there and share your worlds as image cards.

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

## Contributing

Bug reports and pull requests are welcome, and [CONTRIBUTING.md](CONTRIBUTING.md) explains how to validate the shaders locally. To change the soundtrack, edit the [MIDI score](music/README.md) and regenerate the Sound tables.

## License

The shaders and documentation are licensed under [GPL-3.0-only](LICENSE). FastAtmosphere and the GT7 tone mapper keep their MIT notices, and the VOXPOOL map covers and poster are CC BY-SA 4.0. Full credits are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
