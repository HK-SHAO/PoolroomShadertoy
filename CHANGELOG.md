# Changelog

Notable changes to this project are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Unreleased

### Added

- First standalone release under GPL-3.0-only, with English and Simplified Chinese documentation.
- A 57-second camera tour that hands control to the player on any input.
- A music-box arrangement of Satie’s _Gymnopédie No. 1_ in the Sound pass.
- Support for ANGLE D3D11, including fixes for its voxel masks and signed ray steps.
- GLSL ES 3.00 validation of all five passes in CI.

### Changed

- Bake indirect light during loading and start the camera tour after the static atlases are ready.
- Specialized sunlight, reflected caustics, and indirect-light sampling for the poolroom geometry.
- Reduced cold shader compilation work with the existing three-buffer input layout.
