# Rendering notes

## Scene and lighting

The scene was adapted from VOXPOOL’s Poolrooms map. The camera starts in the tiled entrance corridor and loops through the stained-glass bay, submerged mosaic passage, colonnade, and deep pool. The sun is fixed at 07:30 on 21 June 2026 (UTC+08:00), for a reference location at 30° N, 114° E. The sun altitude is about 24.8°.

The daylight preset in `common.glsl` is paired with the voxel and indirect-light tables in `buffer-a.glsl`. Playback time animates the water and score. Changing the scene or daylight requires regenerating the corresponding tables.

The atlas stores opaque and water occupancy in compact voxel columns. Buffer A expands the baked indirect light for 5,050 exposed faces and builds the face lookup and occlusion data. The light blends in over the opening 14 frames. The bake comes from frame 215 of the 1920×1080 render at `a5f26d7`. Its RGB9E5 data uses blocks of literal selectors to avoid per-fragment array initialization on ANGLE D3D11.

Water and glass split the first optical interface into reflected and transmitted paths. Subsequent water interfaces continue transmission or total internal reflection. Solar rays use the fixed sun disk's direction bounds and integrate colored absorption through the panes. Reflected caustic rays test the gallery's repeating posts, lowered ceiling, and end wall analytically within that region. The voxel traversal handles other geometry and ambiguous intersections.

## Passes

| Pass     | Work                                                                                                                             |
| -------- | -------------------------------------------------------------------------------------------------------------------------------- |
| Buffer A | Expands voxel occupancy and indirect light, builds material mips, and updates keyboard, water, photon, and exposure data.        |
| Buffer B | Updates the camera and controls. Gathers caustics, reduces exposure samples, and progressively fills the volumetric cloud atlas. |
| Buffer C | Traces view and optical rays and accumulates radiance and soft shadows with surface-aware reprojection.                          |
| Image    | Applies water film on emergence, exposure, white balance, GT tone mapping, and sRGB encoding.                                    |
| Sound    | Synthesizes the 90-second stereo music-box loop.                                                                                 |

The player reads the previous frame’s history in the feedback passes. Buffer A and B reset their atlases when the viewport changes. Buffer C stores linear radiance in RGB and surface and shadow history in alpha. It rejects mismatched history across water crossings. Underwater views at 1.5 million pixels or more trace a checkerboard sample pattern and reconstruct in Image.

## Validation

The full pipeline was tested on Windows with an Intel Iris Xe (ANGLE D3D11, OpenGL, and Vulkan) and an NVIDIA RTX 4070 Laptop GPU (ANGLE D3D11 and Vulkan). The figures below compare the current shaders with `a5f26d7` in Chromium WebGL 2. The harness uses the shipped pass order and `RGBA32F` feedback. Ranges cover matched dry and submerged views after the caches settled. GPU times exclude presentation overhead.

| Hardware and backend                 | Resolution | Before         | After          |
| ------------------------------------ | ---------- | -------------- | -------------- |
| Intel Iris Xe, ANGLE D3D11           | 1180×664   | 30.48–34.52 ms | 28.93–33.49 ms |
| NVIDIA RTX 4070 Laptop, ANGLE D3D11  | 1920×1080  | 4.88–10.20 ms  | 4.62–9.77 ms   |
| NVIDIA RTX 4070 Laptop, ANGLE Vulkan | 1920×1080  | 4.65–10.31 ms  | 4.55–9.54 ms   |

Intel D3D11 linked all five passes in 48 seconds with parallel compilation, down from 53 seconds in the matched baseline. Buffer A reached link completion after 32 seconds in that run, down from 53 seconds. Serial compilation of the optimized shaders took 72 seconds. Browser caches and compilation scheduling affect first load.

DXBC disassembly of an earlier baked-table layout showed 1,164 unconditional writes to indexable temporary registers per fragment. The literal selectors remove those writes. [ANGLE D3D11 shader compilation](https://chromium.googlesource.com/angle/angle/+/refs/heads/main/src/libANGLE/renderer/d3d/d3d11/Renderer11.cpp#3157)

All active primary surface tags matched the pre-optimization captures across seven views on each backend in the table. Intel D3D11 matched 5,484,640 samples, and each NVIDIA backend matched 11,404,800 samples. Display-image SSIM was at least 0.99953. Intel OpenGL verified keyboard movement. Intel Vulkan and SwiftShader verified odd-sized buffers, resizing, and the **Nearest / Clamp** path. NVIDIA Vulkan rendered both the odd-sized and 4K checkerboard paths and returned to full-frame tracing when the camera left the water.

Two compiler-specific fixes underpin the D3D11 results. Column masks now use left shifts and complements, avoiding sign extension when a GLSL unsigned literal becomes an unsuffixed HLSL decimal literal. The ray and glass traversals construct signed steps explicitly, avoiding HLSL overload selection on the return value of `sign()`.

The Shadertoy screenshots were captured at 1920×1080 on the RTX 4070 Laptop: the [entrance corridor](images/corridor.webp) with ANGLE D3D11, and the [pool surface](images/pool.webp), [underwater passage](images/underwater.webp), and [stained glass](images/stained-glass.webp) with ANGLE Vulkan.

[Microsoft HLSL literal rules](https://github.com/microsoft/hlsl-specs/blob/main/proposals/0017-conforming-literals.md) · [Microsoft HLSL `sign` reference](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/dx-graphics-hlsl-sign)
