# Rendering notes

## Scene and lighting

The scene was adapted from VOXPOOL’s Poolrooms map. The camera starts in the tiled entrance corridor and loops through the stained-glass bay, submerged mosaic passage, colonnade, and deep pool. The sun is fixed at 07:30 on 21 June 2026 (UTC+08:00), for a reference location at 30° N, 114° E. The sun altitude is about 24.8°.

The daylight coefficients are editable in `common.glsl` beside `SUN_WORLD_DIRECTION`. Playback time animates the water and score while the daylight preset stays fixed.

The atlas stores opaque and water occupancy in compact voxel columns. Indirect light is solved per exposed face. GI uses 12 bounce iterations for its initial result, then accumulates 180 more iterations and blends in as it converges. Water and glass split the first optical interface into reflected and transmitted paths. Subsequent water interfaces continue transmission or total internal reflection. A separate solar traversal models colored absorption through the panes.

## Passes

| Pass     | Work                                                                                                                             |
| -------- | -------------------------------------------------------------------------------------------------------------------------------- |
| Buffer A | Builds voxel occupancy, material mips, and the GI atlas. Samples the keyboard and updates water, photon data, and exposure.      |
| Buffer B | Updates the camera and controls. Gathers caustics, reduces exposure samples, and progressively fills the volumetric cloud atlas. |
| Buffer C | Traces view and optical rays and accumulates radiance and soft shadows with surface-aware reprojection.                          |
| Image    | Applies water film on emergence, exposure, white balance, GT tone mapping, and sRGB encoding.                                    |
| Sound    | Synthesizes the 90-second stereo music-box loop.                                                                                 |

The player reads the previous frame’s history in the feedback passes. Buffer A and B reset their atlases when the viewport changes. Buffer C stores linear radiance in RGB and surface and shadow history in alpha. It rejects mismatched history across water crossings. Underwater views at 1.5 million pixels or more trace a checkerboard sample pattern and reconstruct in Image.

## Validation

The full pipeline was tested on Windows with an Intel Iris Xe (ANGLE D3D11, OpenGL, and Vulkan) and an NVIDIA RTX 4070 Laptop GPU (ANGLE D3D11 and Vulkan). The figures below are from a local browser harness running the shipped pass order and `RGBA32F` feedback at fixed camera poses. They describe this Windows machine and Chromium build, with a dry and a submerged view sampled after the caches settled. GPU times are for the rendering passes and exclude presentation overhead.

| Hardware and backend                | Resolution | Rendering time                      |
| ----------------------------------- | ---------- | ----------------------------------- |
| Intel Iris Xe, ANGLE D3D11          | 1180×664   | About 31–33 ms on the sampled views |
| Intel Iris Xe, ANGLE D3D11          | 640×360    | About 10–12 ms on the sampled views |
| NVIDIA RTX 4070 Laptop, ANGLE D3D11 | 1920×1080  | 8.42 ms dry, 6.15 ms underwater     |

Intel D3D11 linked all five passes in about 53 seconds with parallel compilation and 121 seconds when linked serially in the harness. The same Iris Xe on Intel Vulkan completed linking and its first draw in about 3 seconds. Browser caches and compilation scheduling affect first load.

The Intel D3D11 and NVIDIA Vulkan outputs had one different primary surface tag across five matched 1180×664 captures (3,917,600 pixels). NVIDIA D3D11 and Vulkan matched all 11,404,800 active primary tags across seven 1080p views, including the packed underwater path.

Two compiler-specific fixes underpin the D3D11 results. Column masks now use left shifts and complements, avoiding sign extension when a GLSL unsigned literal becomes an unsuffixed HLSL decimal literal. The ray and glass traversals construct signed steps explicitly, avoiding HLSL overload selection on the return value of `sign()`.

The Shadertoy screenshots were captured at 1920×1080 on the RTX 4070 Laptop: the [entrance corridor](images/corridor.webp) with ANGLE D3D11, and the [pool surface](images/pool.webp), [underwater passage](images/underwater.webp), and [stained glass](images/stained-glass.webp) with ANGLE Vulkan.

[Microsoft HLSL literal rules](https://github.com/microsoft/hlsl-specs/blob/main/proposals/0017-conforming-literals.md) · [Microsoft HLSL `sign` reference](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/dx-graphics-hlsl-sign)
