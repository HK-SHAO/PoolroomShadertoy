// SPDX-License-Identifier: GPL-3.0-only

import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, rmdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const vertex = `#version 300 es
void main() {
  gl_Position = vec4(vec2((gl_VertexID << 1) & 2, gl_VertexID & 2) * 2.0 - 1.0, 0.0, 1.0);
}
`;

const fragmentHeader = `#version 300 es
precision highp float;
precision highp int;
uniform vec3 iResolution;
uniform float iTime, iTimeDelta, iFrameRate, iSampleRate;
uniform int iFrame;
uniform vec4 iMouse, iDate;
uniform vec3 iChannelResolution[4];
uniform float iChannelTime[4];
uniform highp sampler2D iChannel0, iChannel1, iChannel2, iChannel3;
out vec4 fragOutput;
`;

const imageMain = `void main() {
  mainImage(fragOutput, gl_FragCoord.xy);
}
`;

const soundMain = `void main() {
  int sampleIndex = int(gl_FragCoord.x) + int(gl_FragCoord.y) * 512;
  fragOutput = vec4(mainSound(sampleIndex, float(sampleIndex) / iSampleRate), 0.0, 1.0);
}
`;

const passes = ["buffer-a.glsl", "buffer-b.glsl", "buffer-c.glsl", "image.glsl", "sound.glsl"];
const root = new URL("../", import.meta.url);
const common = readFileSync(new URL("common.glsl", root), "utf8");
const executable = process.argv[2];
const directory = mkdtempSync(join(tmpdir(), "poolrooms-glsl-"));
const vertexFile = join(directory, "preview.vert");
const fragmentFile = join(directory, "preview.frag");

try {
  writeFileSync(vertexFile, vertex);
  let validator = executable ?? "glslang";
  for (const pass of passes) {
    const source = readFileSync(new URL(pass, root), "utf8");
    const main = pass === "sound.glsl" ? soundMain : imageMain;
    writeFileSync(
      fragmentFile,
      `${fragmentHeader}#line 1 1\n${common}\n#line 1 2\n${source}\n#line 1 3\n${main}`,
    );

    const args = ["-l", vertexFile, fragmentFile];
    const options = { encoding: "utf8" };
    let result = spawnSync(validator, args, options);
    if (result.error?.code === "ENOENT" && validator === "glslang" && !executable) {
      validator = "glslangValidator";
      result = spawnSync(validator, args, options);
    }
    if (result.error?.code === "ENOENT") {
      throw new Error(`Install glslang or pass its executable path to ${process.argv[1]}.`);
    }
    if (result.error) throw result.error;

    if (result.status === 0) {
      console.log(`PASS ${pass}`);
    } else {
      const names = ["Shader header", "common.glsl", pass, "Shader entry point"];
      const diagnostics = `${result.stdout}${result.stderr}`.replace(
        /^((?:ERROR|WARNING): )([0-3]):/gm,
        (_, prefix, sourceId) => `${prefix}${names[Number(sourceId)]}:`,
      );
      console.error(`FAIL ${pass}\n${diagnostics.trimEnd()}`);
      process.exitCode = 1;
    }
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
} finally {
  rmSync(vertexFile, { force: true });
  rmSync(fragmentFile, { force: true });
  rmdirSync(directory);
}
