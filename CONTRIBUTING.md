# Contributing

Issues and pull requests are welcome. For a rendering, playback, or input bug, the [bug report form](https://github.com/HK-SHAO/PoolroomsShadertoy/issues/new?template=bug_report.yml) asks for the details that make it reproducible: browser, GPU and graphics backend, viewport size, and roughly where the camera was.

## Validating a change

The offline check needs [Node.js](https://nodejs.org/) and the [glslang](https://github.com/KhronosGroup/glslang) validator. It links every pass as GLSL ES 3.00, the same check CI runs:

```bash
node tools/validate-shaders.mjs [path/to/glslang]
```

A clean link says nothing about how a change looks or how fast it runs, so test visible changes in Shadertoy too:

1. Import all tabs with the wiring from the [README](README.md) and reset playback.
2. Let the tour leave the entrance, and look at the water from above and below.
3. If you touched ray traversal or data packing, also try an odd-sized viewport and, if you can, ANGLE D3D11. Both have caught bugs that other setups missed.
4. When comparing before and after, keep the camera position, time, viewport, and filter mode the same. Cold compile time and steady frame time are worth reporting separately.

For soundtrack changes, follow [music/README.md](music/README.md), run `node tools/pack-sound.mjs --check`, and listen across the loop point.

## Pull requests

Keep each pull request to one change. Say what changed and how you tested it, including the browser and backend, and attach matched before-and-after captures for anything visible. Contributions are accepted under the [repository license](LICENSE), and any third-party code needs its notice added to [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Releases

Maintainers tag a release after CI passes and a fresh Shadertoy import works, moving the `Unreleased` entries in [CHANGELOG.md](CHANGELOG.md) under the new version.
