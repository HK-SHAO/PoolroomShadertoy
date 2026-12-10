/* SPDX-FileCopyrightText: 2026 HK-SHAO
SPDX-FileCopyrightText: 2025 Polyphony Digital Inc.
SPDX-License-Identifier: GPL-3.0-only AND MIT

Update: Pre-calculated data has been removed,
reducing code by 70%, while maintaining the same
visual effects and adding a looping animation.
Compilation speed has also been increased by 4 times!

Inspired by https://www.shadertoy.com/view/wfyBRy
Project VOXPOOL: https://shao.fun/voxpool

Explore a sunlit voxel poolroom with rippling water,
volumetric clouds, and a music-box rendition
of “We Wish You a Merry Christmas.”

Click the preview to focus and enable sound.
Move with WASD or the arrow keys.
Drag with the left mouse button or use IJKL to look.
Hold Shift to sprint.
Hold Q, C, or Ctrl to crouch or dive.
Hold and release Space or E to jump.
Hold either while swimming to rise.
Press R to return to the start.

Tags: voxel, poolrooms, liminal, raytracing, water, clouds, music

Please contact M(at)SHAO.FUN if needed. */

/* GT7 tone mapping, Copyright (c) 2025 Polyphony Digital Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE. */
vec3 repoPqEncode(vec3 c) {
    vec3 y = pow(max(c, vec3(0.0)) * 0.01, vec3(0.1593017578125));
    return pow((0.8359375 + 18.8515625 * y) / (1.0 + 18.6875 * y), vec3(78.84375));
}

vec3 repoPqDecode(vec3 c) {
    vec3 n = pow(clamp(c, 0.0, 1.0), vec3(1.0 / 78.84375));
    return 100.0 * pow(max(n - 0.8359375, vec3(0.0)) / (18.8515625 - 18.6875 * n), vec3(1.0 / 0.1593017578125));
}

vec3 repoRgbToICtCp(vec3 c) {
    vec3 lms = mat3(vec3(1688, 683, 99), vec3(2146, 2951, 309), vec3(262, 462, 3688)) * c / 4096.0;
    return mat3(vec3(2048, 6610, 17933), vec3(2048, -13613, -17390), vec3(0, 7003, -543)) * repoPqEncode(lms) / 4096.0;
}

vec3 repoICtCpToRgb(vec3 c) {
    vec3 lms = mat3(vec3(1.0), vec3(0.00860904, -0.00860904, 0.560031), vec3(0.11103, -0.11103, -0.320627)) * c;
    return max(mat3(vec3(3.43661, -0.79133, -0.0259499), vec3(-2.50645, 1.9836, -0.0989137), vec3(0.0698454, -0.192271, 1.12486)) * repoPqDecode(lms), vec3(0.0));
}

vec3 repoGtCurve(vec3 c, float peak) {
    const float k = (0.444 - 1.0) / (0.25 - 1.0);
    vec3 shoulder = peak * (0.444 + k - k * exp((0.444 - c / peak) / k));
    float toeEnd = min(0.538, 0.444 * peak);
    vec3 low = min(c, vec3(toeEnd));
    vec3 toe = mix(toeEnd * pow(low / toeEnd, vec3(1.280)), c, smoothstep(vec3(0.0), vec3(toeEnd), low));
    return mix(shoulder, toe, lessThan(c, vec3(0.444 * peak)));
}

vec3 repoFit709(vec3 c) {
    float y = clamp(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
    vec3 d = c - vec3(y);
    vec3 room = mix(vec3(y), vec3(1.0 - y), greaterThan(d, vec3(0.0)));
    vec3 s = room / max(abs(d), vec3(1e-10));
    return clamp(vec3(y) + d * min(1.0, min(s.x, min(s.y, s.z))), 0.0, 1.0);
}

vec3 repoToneMap709(vec3 rgb) {
    vec3 positive = max(rgb, vec3(0.0));
    if (all(equal(positive, vec3(positive.g)))) return min(repoGtCurve(positive * 2.5, 2.5) * 0.4, vec3(1.0));
    const mat3 to2020 = mat3(vec3(0.627403896, 0.069097289, 0.016391439), vec3(0.329283038, 0.919540395, 0.088013308), vec3(0.043313066, 0.011362316, 0.895595253));
    const mat3 to709 = mat3(vec3(1.660491002, -0.124550475, -0.018150763), vec3(-0.587641139, 1.132899897, -0.100578898), vec3(-0.072849863, -0.008349422, 1.118729661));
    vec3 color = to2020 * positive * 2.5;
    vec3 ucs = repoRgbToICtCp(color);
    vec3 skewed = repoGtCurve(color, 2.5);
    vec3 skewedUcs = repoRgbToICtCp(skewed);
    float chroma = 1.0 - smoothstep(0.98, 1.16, ucs.x / 0.6025591549907524);
    vec3 scaled = repoICtCpToRgb(vec3(skewedUcs.x, ucs.yz * chroma));
    vec3 mapped = min(mix(skewed, scaled, 0.6), vec3(2.5)) * 0.4;
    return repoFit709(to709 * mapped);
}

vec3 repoSrgb(vec3 c) {
    vec3 x = max(c, vec3(0.0));
    return mix(1.055 * pow(x, vec3(1.0 / 2.4)) - 0.055, 12.92 * x, lessThanEqual(x, vec3(0.0031308)));
}

vec2 repoLensFilm(vec2 p, float age, float duration, float phase) {
    float remaining = 1.0 - age / duration;
    float drain = remaining * remaining;
    float front = mix(-0.65, 0.65, 1.0 - drain)
        + 0.08 * sin(p.x * 5.0 + phase) + 0.025 * sin(p.x * 11.0 - phase);
    float sheet = smoothstep(front - 0.12, front + 0.12, p.y);
    float edge = 1.0 - smoothstep(0.0, 0.13, abs(p.y - front));
    return drain * vec2(
        sin(p.x * 7.0 + p.y * 3.0 + phase) * 0.009 * sheet,
        cos(p.y * 5.0 - p.x * 3.0 - age * 3.0) * 0.009 * sheet + 0.025 * edge);
}

vec2 repoLensDrops(vec2 screen, float aspect, float age, uint event) {
    vec2 grid = vec2(clamp(floor(aspect * 4.0), 1.0, 9.0), 4.0);
    vec2 point = screen * grid;
    uvec2 cell = uvec2(point);
    uint hash = repoMix32(cell.x + 17u * cell.y + 0x9e3779b9u * (event + 1u));
    vec4 seed = vec4((uvec4(hash) >> uvec4(0, 8, 16, 24)) & 255u) * (1.0 / 255.0);
    if (seed.w < 0.38) return vec2(0.0);

    vec2 cellSize = vec2(aspect, 1.0) / grid;
    float fade = 1.0 - smoothstep(1.5 + 1.15 * seed.z, LENS_MAX_AGE, age);
    float size = min(0.009 + 0.026 * seed.y * seed.y, 0.16 * min(cellSize.x, cellSize.y));
    float slide = smoothstep(0.12, 2.8, age) * smoothstep(0.014, 0.032, size);
    float radius = size * (0.78 + 0.22 * fade);
    vec2 shape = radius * vec2(1.0, 1.0 + 0.4 * slide);
    vec2 margin = shape / cellSize + 0.025;
    vec2 start = vec2(0.12 + 0.76 * seed.x, 0.12 + 0.46 * seed.z);
    vec2 path = vec2(start.x, mix(start.y, 0.94, slide));
    vec2 center = mix(margin, 1.0 - margin, path);
    vec2 p = (fract(point) - center) * cellSize;
    vec2 lens = p / shape;
    float cap = max(0.0, 1.0 - dot(lens, lens));
    vec2 offset = -2.05 * radius * cap * cap * lens * vec2(1.0, radius / shape.y);

    if (abs(lens.x) < 0.18 && lens.y < -0.5 && slide > 0.0) {
        float travel = (path.y - start.y) * (1.0 - 2.0 * margin.y) * cellSize.y;
        float along = -p.y;
        float tail = (1.0 - smoothstep(0.45 * travel, travel + radius, along))
            * smoothstep(0.5 * shape.y, shape.y, along);
        float cross = lens.x / 0.18;
        float rim = 1.0 - cross * cross;
        offset.x -= 0.32 * radius * cross * rim * rim * tail * slide;
    }
    return offset * (fade * fade);
}

vec4 checkerRead(ivec2 p) {
    return texelFetch(iChannel0, ivec2(p.x / 2, p.y), 0);
}

float checkerGradient(vec4 a, vec4 b) {
    float x = repoAdaptLuminance(a.rgb);
    float y = repoAdaptLuminance(b.rgb);
    float tagEdge = float(frameTag(historyData(a.w)) != frameTag(historyData(b.w)));
    return abs(x - y) / max(0.03 + x + y, 1e-5) + tagEdge * 0.75;
}

vec3 checkerColor(ivec2 p, ivec2 size) {
    if (((p.x ^ p.y) & 1) == 0) return checkerRead(p).rgb;
    ivec2 edge = size - 1;
    int left = p.x == 0 ? 1 : p.x - 1;
    int right = p.x == edge.x ? left : p.x + 1;
    int down = p.y == 0 ? 1 : p.y - 1;
    int up = p.y == edge.y ? down : p.y + 1;
    vec4 a = checkerRead(ivec2(left, p.y));
    vec4 b = checkerRead(ivec2(right, p.y));
    vec4 c = checkerRead(ivec2(p.x, down));
    vec4 d = checkerRead(ivec2(p.x, up));
    float x = checkerGradient(a, b) + 0.05 + float(left == right) * 0.5;
    float y = checkerGradient(c, d) + 0.05 + float(down == up) * 0.5;
    float across = y / (x + y);
    vec3 result = 0.5 * mix(c.rgb + d.rgb, a.rgb + b.rgb, across);
    uint tag = frameTag(historyData(a.w));
    if (tag != 0u && tag == frameTag(historyData(b.w)) && tag == frameTag(historyData(c.w)) &&
        tag == frameTag(historyData(d.w)) && all(greaterThanEqual(p, ivec2(3))) &&
        all(lessThanEqual(p, edge - 3))) {
        vec4 leftFar = checkerRead(p - ivec2(3, 0));
        vec4 rightFar = checkerRead(p + ivec2(3, 0));
        vec4 downFar = checkerRead(p - ivec2(0, 3));
        vec4 upFar = checkerRead(p + ivec2(0, 3));
        if (tag == frameTag(historyData(leftFar.w)) && tag == frameTag(historyData(rightFar.w)) &&
            tag == frameTag(historyData(downFar.w)) && tag == frameTag(historyData(upFar.w))) {
            vec3 farColor = 0.5 * mix(downFar.rgb + upFar.rgb, leftFar.rgb + rightFar.rgb, across);
            vec3 lo = min(min(a.rgb, b.rgb), min(c.rgb, d.rgb));
            vec3 hi = max(max(a.rgb, b.rgb), max(c.rgb, d.rgb));
            result = clamp(result + (result - farColor) * 0.125, lo, hi);
        }
    }
    return result;
}

vec3 repoLensSample(vec2 pixel, float packet) {
    ivec2 size = textureSize(iChannel0, 0);
    if (any(lessThanEqual(size, ivec2(0)))) return vec3(0.0);
    vec2 source = pixel;
    if (any(notEqual(size, ivec2(iResolution.xy)))) source *= vec2(size) / iResolution.xy;
    if (repoCheckerboardActive(iChannel0, size)) return checkerColor(min(ivec2(source), size - 1), size);
    if (repoLensActive(packet)) {
        LensWetness lens = repoDecodeLens(packet);
        vec2 uv = pixel / iResolution.xy;
        vec2 screen = vec2(uv.x, 1.0 - uv.y);
        float aspect = iResolution.x / iResolution.y;
        vec2 scale = vec2(aspect, -1.0);
        vec2 shift = repoLensDrops(screen, aspect, lens.age, lens.seed) / scale;
        shift /= 1.0 + length(shift) / 0.03;
        if (lens.age < lens.duration) {
            vec2 p = (screen - 0.5) * vec2(aspect, 1.0);
            shift += repoLensFilm(p, lens.age, lens.duration, float(lens.seed) * 2.4) / scale;
        }
        if (any(notEqual(shift, vec2(0.0)))) {
            vec2 margin = 0.5 / iResolution.xy;
            vec2 available = max(min(uv, 1.0 - uv) - margin, vec2(0.0));
            vec2 edge = smoothstep(vec2(0.0), 1.25 * abs(shift) + margin, available);
            shift *= edge * smoothstep(0.0, 0.05, lens.age);
            return repoBilinear(iChannel0, source + shift * vec2(size), size).rgb;
        }
    }
    return texelFetch(iChannel0, min(ivec2(source), size - 1), 0).rgb;
}

vec2 repoSpinner(vec2 fragCoord, float time) {
    float scale = iResolution.y;
    vec2 p = fragCoord - 0.5 * iResolution.xy;
    float radius = 0.032 * scale;
    float width = max(0.0045 * scale, 1.25);
    float ring = abs(length(p) - radius);
    if (ring >= 0.5 * width + max(0.25 * radius, 0.5)) return vec2(0.0);
    float cycle = mod(time, 14.0) / 1.4;
    vec2 phase = vec2(cycle, cycle + 0.5);
    vec2 sweep = floor(phase) + smoothstep(0.0, 1.0, fract(phase));
    float tail = TAU * (0.55 * cycle + 0.75 * sweep.x);
    float span = TAU * (0.04 + 0.75 * (sweep.y - sweep.x));
    float angle = mod((p.x == 0.0 ? sign(p.y) * TAU * 0.25 : atan(p.y, p.x)) - tail, TAU);
    vec2 head = radius * vec2(cos(tail + span), sin(tail + span));
    vec2 base = radius * vec2(cos(tail), sin(tail));
    float arc = angle <= span ? ring : min(length(p - head), length(p - base));
    float stroke = clamp(0.5 * width - arc + 0.5, 0.0, 1.0);
    float track = 0.2 * clamp(0.5 * width - ring + 0.5, 0.0, 1.0);
    float halo = 0.35 * (1.0 - smoothstep(0.5 * width, 0.5 * width + 0.25 * radius, min(arc, ring)));
    return vec2(max(stroke, track), halo);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    RepoDisplayState display = repoDisplayState(iChannel1, iTime);
    vec3 color = repoLensSample(fragCoord, display.lensPacket);
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) * (2.0 / iResolution.y);
    float vignette = 1.0 - 0.06845508 * smoothstep(0.55, 1.5, length(uv));
    vec3 mapped = repoToneMap709(repoApplyAdapt(display, color) * vignette);
    vec3 encoded = repoSrgb(mapped);
    uvec2 pixel = uvec2(floor(vec2(fragCoord.x, iResolution.y - fragCoord.y)));
    uvec3 noise = repoPcg3d(uvec3(pixel, 0x9e3779b9u));
    float dither = (repoU01(noise.x) - repoU01(noise.y)) / 255.0;
    float loading = smoothstep(0.0, 0.08, display.loading);
    if (loading > 0.0) {
        vec2 spinner = repoSpinner(fragCoord, iTime) * loading;
        encoded = mix(mix(encoded, vec3(0.0), spinner.y), vec3(1.0), spinner.x);
    }
    vec3 room = clamp(min(encoded, 1.0 - encoded) * 255.0, 0.0, 1.0);
    fragColor = vec4(clamp(encoded + dither * room, 0.0, 1.0), 1.0);
}
