# Rendering notes

## Scene and lighting

The scene was adapted from VOXPOOL’s Poolrooms map. The camera starts in the tiled entrance corridor and loops through the stained-glass bay, submerged mosaic passage, colonnade, and deep pool. The sun is fixed at 07:30 on 21 June 2026 (UTC+08:00), for a reference location at 30° N, 114° E. The sun altitude is about 24.8°.

The daylight preset in `common.glsl` stays fixed while playback animates the water. Buffer A builds the light atlas directly from the voxel geometry and the daylight preset during loading.

The atlas stores opaque and water occupancy in compact voxel columns. Buffer A builds the face directory and ambient occlusion, then samples direct light once and solves diffuse transport over 5,050 exposed faces. The interior solver uses the original 192 rounds at 32 rays per face. Exterior irradiance is initialized once, and neighboring interpolation taps are published after the solve. The voxel rays for the bake account for solids and stained glass.

The camera stays at the entrance while indirect light, material mips, and the cloud atlas finish. The main view and caustic gather wait for the static assets. After a brief view warm-up, the loading ring and cover fade and the tour begins. Both feedback copies retain the completed atlases for playback.

Water and glass split the first optical interface into reflected and transmitted paths. Subsequent water interfaces continue transmission or total internal reflection. Solar rays use the fixed sun disk's direction bounds and integrate colored absorption through the panes. Reflected caustic rays test the gallery's repeating posts, lowered ceiling, and end wall analytically within that region. The voxel traversal handles other geometry and ambiguous intersections.

## Passes

| Pass     | Work                                                                                                                             |
| -------- | -------------------------------------------------------------------------------------------------------------------------------- |
| Buffer A | Builds voxel occupancy, indirect light, and material mips, and updates keyboard, water, photon, and exposure data.               |
| Buffer B | Updates the camera and controls. Gathers caustics, reduces exposure samples, and progressively fills the volumetric cloud atlas. |
| Buffer C | Traces view and optical rays and accumulates radiance and soft shadows with surface-aware reprojection.                          |
| Image    | Applies water film on emergence, exposure, white balance, GT tone mapping, and sRGB encoding.                                    |
| Sound    | Synthesizes the 90-second stereo music-box loop.                                                                                 |

The player reads the previous frame’s history in the feedback passes. Buffer A and B reset their atlases when the viewport changes. Buffer C stores linear radiance in RGB and surface and shadow history in alpha. It rejects mismatched history across water crossings. Underwater views at 1.5 million pixels or more trace a checkerboard sample pattern and reconstruct in Image.

## Validation

The browser harness uses Chromium WebGL 2, the shipped pass order, and `RGBA32F` feedback. On Windows, the runtime bake matched all 5,050 face centers and 35,038 valid interpolation taps of `a5f26d7` bit for bit on Intel D3D11 and NVIDIA Vulkan at full atlas capacity.

Steady GPU times below compare the runtime bake with the embedded light table in `d8ca1d8`. The ranges cover matched views after loading and exclude presentation overhead.

| Hardware and backend                 | Resolution | Embedded light | Runtime bake   |
| ------------------------------------ | ---------- | -------------- | -------------- |
| Intel Iris Xe, ANGLE D3D11           | 1180×664   | 28.93–31.51 ms | 28.02–31.01 ms |
| NVIDIA RTX 4070 Laptop, ANGLE Vulkan | 1920×1080  | 4.57–9.32 ms   | 4.56–9.33 ms   |

On the Iris Xe, the full runtime pipeline linked in about 49 seconds with parallel compilation, compared with 48 seconds for the embedded-light build. Shader compilation and atlas loading are separate stages. At a 60 Hz test cadence the tour began about four seconds after the first rendered frame. Browser caches and frame cadence affect first load.

The window-photon path addresses its two receiver planes directly. This removes a dynamically indexed structure array from the ANGLE-generated HLSL. In an isolated Intel D3D11 test the specialization reduced steady Buffer A time from 3.46 ms to 1.01 ms, and all channels of the captured feedback textures matched bit for bit. [ANGLE D3D11 shader compilation](https://chromium.googlesource.com/angle/angle/+/refs/heads/main/src/libANGLE/renderer/d3d/d3d11/Renderer11.cpp#3157)

Matched views retained all primary surface tags. Tests also covered startup control lock, held-key release, the loading fade, an odd-sized viewport, and the **Nearest / Clamp** sampling path.

Two compiler-specific fixes underpin the D3D11 results. Column masks now use left shifts and complements, avoiding sign extension when a GLSL unsigned literal becomes an unsuffixed HLSL decimal literal. The ray and glass traversals construct signed steps explicitly, avoiding HLSL overload selection on the return value of `sign()`.

The Shadertoy screenshots were captured at 1920×1080 on the RTX 4070 Laptop: the [entrance corridor](images/corridor.webp) with ANGLE D3D11, and the [pool surface](images/pool.webp), [underwater passage](images/underwater.webp), and [stained glass](images/stained-glass.webp) with ANGLE Vulkan.

[Microsoft HLSL literal rules](https://github.com/microsoft/hlsl-specs/blob/main/proposals/0017-conforming-literals.md) · [Microsoft HLSL `sign` reference](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/dx-graphics-hlsl-sign)
