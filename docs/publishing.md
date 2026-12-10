# Publishing on GitHub

Run Git commands from this repository’s root. `git rev-parse --show-toplevel` should identify the standalone checkout. Review `git ls-tree -r --name-only HEAD` before the first public push.

Use an empty repository so its default branch can start at this project’s first commit. A suitable repository name is `poolrooms-shadertoy`. Suggested description and topics follow.

> An interactive WebGL 2 voxel poolrooms scene for Shadertoy, with procedural daylight, water optics, and GPU audio.

`shadertoy`, `glsl`, `webgl2`, `voxels`, `ray-tracing`, `procedural-generation`

In repository settings, set `main` as the default branch, enable issues and private vulnerability reporting, and upload [the social preview](images/social-preview.jpg). Confirm that GitHub recognizes GPLv3 and that links, images, and issue forms render. Use the shader validation workflow as a required check if you enable branch protection.

Before tagging a release, pass the workflow, test an import using the public sources, and move the relevant changelog entries into a version section. GitHub’s generated source archive contains the complete shader tabs and wiring instructions.

[GitHub repository best practices](https://docs.github.com/en/repositories/creating-and-managing-repositories/best-practices-for-repositories)
