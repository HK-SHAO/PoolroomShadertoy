# Contributing

File a GitHub issue for a reproducible rendering, playback, or input problem. Include the affected revision, viewport dimensions, browser version, GPU and graphics backend, and the camera position or approximate tour time. A screenshot or short recording helps identify the failing surface or pass. Never attach browser profiles, credentials, or API keys.

## Validate a change

1. With [Node.js](https://nodejs.org/) and the [Khronos glslang command-line validator](https://github.com/KhronosGroup/glslang) installed, run `node tools/validate-shaders.mjs` from the repository root. You can pass the validator executable as the first argument.
2. Import all tabs with the wiring in the [README](README.md) and reset time. Let the tour leave the entrance and check both sides of the water surface. Changes to traversal or packing should also be tested with an odd-sized viewport and on ANGLE D3D11 when available.
3. Compare the same camera position, time, viewport, and filter mode when measuring differences. Record cold link time separately from steady frame time.
4. For Sound changes, follow the [score regeneration instructions](music/README.md), run `node tools/pack-sound.mjs --check`, and listen across the loop boundary with the speaker enabled.

The offline check links every pass as GLSL ES 3.00. Visual correctness and backend performance still require WebGL rendering tests.

Keep a pull request focused. Describe what changed, how it was verified, and any device or backend constraints. Include a matched before-and-after capture for a visible change. Submit material you have permission to distribute under the [repository license](LICENSE), and retain applicable [third-party notices](THIRD_PARTY_NOTICES.md).

## Release

Before tagging, pass the shader validation workflow, test a Shadertoy import from the published sources, and move the relevant [changelog](CHANGELOG.md) entries into a version section. The [social preview](docs/images/social-preview.jpg) can be uploaded in GitHub repository settings.
