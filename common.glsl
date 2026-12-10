// SPDX-FileCopyrightText: 2026 HK-SHAO
// SPDX-FileCopyrightText: 2024 Felix Westin
// SPDX-License-Identifier: GPL-3.0-only AND MIT

precision highp float;
precision highp int;
precision highp sampler2D;

vec4 repoFetch(highp sampler2D atlas, ivec2 at, int level) {
    return texelFetch(atlas, at, level);
}

#define texelFetch repoFetch

const ivec2 REPO_KEYBOARD_STATE = ivec2(0);
const ivec2 REPO_ATLAS_STATE = ivec2(9, 0);

bool repoAtlasHasLinear(highp sampler2D atlas, ivec2 size) {
    if (size.x <= REPO_ATLAS_STATE.x) return false;
    float width = float(size.x);
    float left = texelFetch(atlas, REPO_ATLAS_STATE - ivec2(1, 0), 0).x;
    vec2 edge = vec2(REPO_ATLAS_STATE) + vec2(0.0, 0.5);
    float sampleAtEdge = textureLod(atlas, edge / vec2(size), 0.0).x;
    return abs(sampleAtEdge - 0.5 * (left + width)) < 0.25 * abs(left - width);
}

vec4 repoBilinear(highp sampler2D atlas, vec2 at, ivec2 size) {
    vec2 p = clamp(at - 0.5, vec2(0.0), vec2(size - 1));
    ivec2 lo = ivec2(p);
    ivec2 hi = min(lo + 1, size - 1);
    vec2 w = fract(p);
    vec4 a = mix(texelFetch(atlas, lo, 0), texelFetch(atlas, ivec2(hi.x, lo.y), 0), w.x);
    vec4 b = mix(texelFetch(atlas, ivec2(lo.x, hi.y), 0), texelFetch(atlas, hi, 0), w.x);
    return mix(a, b, w.y);
}

vec4 repoAtlasSample(highp sampler2D atlas, vec2 at, ivec2 size, bool hardwareLinear) {
    if (hardwareLinear) return textureLod(atlas, at / vec2(size), 0.0);
    return repoBilinear(atlas, at, size);
}

bool repoHardwareLinear = false;

const float POOL_EDGE = 1.5;
const float FACADE_EDGE = -2.5;
const float INNER_WALL = 6.5;
const float ROOF = 5.0;
const float BAY = 4.0;
const float START = -20.0;
const float FAR = 1000.0;
const float WATER_IOR = 1.333;
const float WINDOW_Z_MIN = -14.0;
const float WINDOW_Z_MAX = WINDOW_Z_MIN + 3.0;
const vec3 WATER_ABSORPTION = vec3(0.37375, 0.05474, 0.01656);
const vec3 SUN_WORLD_DIRECTION = vec3(0.88139039497, 0.41939961309, -0.21738200521);
const float SUN_RADIUS = 0.00457654633;
const float SUN_SOURCE = 0.60044219097;
const vec3 KEY_RADIANCE = vec3(0.52541877834, 0.46843099383, 0.37341403171);
const vec3 SKY_WIND = vec3(77.56427364843, -82.22570945928, -116.34641047288);
const vec3 SUN_DIRECTION = SUN_WORLD_DIRECTION * vec3(-1, 1, 1);
const vec2 SUN_HORIZONTAL = SUN_WORLD_DIRECTION.xz;
const vec2 SUN_FRAME = SUN_HORIZONTAL / (1.0 + SUN_DIRECTION.y);
const float SUN_FRAME_XZ = SUN_FRAME.x * SUN_HORIZONTAL.y;
const vec3 SUN_BITANGENT = vec3(SUN_FRAME.x * SUN_HORIZONTAL.x - 1.0, SUN_DIRECTION.x, -SUN_FRAME_XZ);
const vec3 SUN_TANGENT = vec3(SUN_FRAME_XZ, -SUN_DIRECTION.z, 1.0 - SUN_FRAME.y * SUN_HORIZONTAL.y);
const float WINDOW_WATER_Z_MAX = WINDOW_Z_MAX + (POOL_EDGE - FACADE_EDGE) * SUN_DIRECTION.z / SUN_DIRECTION.x + 0.08;
const float CONTROL_STAND = 1.38;
const vec3 SPAWN_EYE = vec3(4.0, CONTROL_STAND, -24.0);
const vec2 SPAWN_ANGLES = vec2(0.0);
const float VIEW_SCALE = 1.2017212381;
const int ADAPT_SAMPLES = 32;
const int ADAPT_ROWS = ADAPT_SAMPLES + 2;

const int SKY = 0;
const int SOLID = 1;
const int WATER = 2;

const float TAU = 6.283185307179586;

uvec3 repoPcg3d(uvec3 v) {
    v = v * 1664525u + 1013904223u;
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    v ^= v >> uvec3(16u);
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    return v;
}

float repoU01(uint h) {
    return float(h >> 8u) * 5.960464477539063e-8;
}

float repoWaterHash(ivec2 p) {
    return repoU01(repoPcg3d(uvec3(uvec2(p & ivec2(1023)), 0x77617472u)).x);
}

struct RepoWaterField {
    float value;
    vec2 grad;
    vec3 curve;
};

RepoWaterField repoNoiseField(vec2 p0, float scale, vec2 r, vec2 phase) {
    mat2 rotation = mat2(r.x, r.y, -r.y, r.x);
    vec2 p = rotation * p0 * scale + phase;
    ivec2 i = ivec2(floor(p));
    vec2 f = fract(p);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    vec2 du = 30.0 * f * f * (f - 1.0) * (f - 1.0) * scale;
    vec2 ddu = 60.0 * f * (2.0 * f * f - 3.0 * f + 1.0) * scale * scale;
    float a = repoWaterHash(i);
    float b = repoWaterHash(i + ivec2(1, 0));
    float c = repoWaterHash(i + ivec2(0, 1));
    float d = repoWaterHash(i + ivec2(1, 1));
    float x0 = mix(a, b, u.x);
    float x1 = mix(c, d, u.x);
    float gx = mix(b - a, d - c, u.y);
    float gz = x1 - x0;
    vec2 grad = vec2(gx, gz) * du;
    vec3 h = vec3(gx * ddu.x, gz * ddu.y, (a - b - c + d) * du.x * du.y);
    vec2 rr = r * r;
    float crossTerm = r.x * r.y;
    return RepoWaterField(mix(x0, x1, u.y), transpose(rotation) * grad,
        vec3(rr.x * h.x + rr.y * h.y + 2.0 * crossTerm * h.z,
             rr.y * h.x + rr.x * h.y - 2.0 * crossTerm * h.z,
             crossTerm * (h.y - h.x) + (rr.x - rr.y) * h.z));
}

RepoWaterField repoWaterProduct(RepoWaterField a, RepoWaterField b) {
    vec3 crossTerm = vec3(2.0 * a.grad * b.grad, a.grad.x * b.grad.y + a.grad.y * b.grad.x);
    return RepoWaterField(a.value * b.value, a.grad * b.value + b.grad * a.value,
        a.curve * b.value + b.curve * a.value + crossTerm);
}

RepoWaterField repoWaterField(vec2 worldXZ, float cone, float time) {
    RepoWaterField swell = repoWaterProduct(
        repoNoiseField(worldXZ, 4.0, vec2(0.8, 0.6), mod(time * vec2(0.064, 0.448), 1024.0)),
        repoNoiseField(worldXZ, 2.5, vec2(0.28, -0.96), mod(time * vec2(-0.155, 0.085), 1024.0)));
    vec2 theta = worldXZ * vec2(1.5, 1.0) + mod(time * vec2(0.5, 0.6), TAU);
    vec2 s = sin(theta);
    vec2 c = cos(theta);
    float sinProduct = s.x * s.y;
    float swellKeep = exp(-0.5 * (cone / 0.42) * (cone / 0.42));
    float chopKeep = 0.0038 * exp(-0.5 * (cone / 0.055) * (cone / 0.055));
    float height = swell.value * 0.015 + sinProduct * 0.012;
    vec2 grad = (swell.grad * 0.015 + vec2(1.5 * c.x * s.y, s.x * c.y) * 0.012) * swellKeep;
    vec3 curve = (swell.curve * 0.015 + vec3(-2.25 * sinProduct, -sinProduct, 1.5 * c.x * c.y) * 0.012) * swellKeep;
    if (chopKeep > 1e-5) {
        RepoWaterField chop = repoWaterProduct(
            repoNoiseField(worldXZ, 6.5, vec2(0.6, -0.8), mod(time * vec2(0.065, -0.845), 1024.0)),
            repoNoiseField(worldXZ, 4.8, vec2(0.96, 0.28), mod(time * vec2(-0.46848, 0.06336), 1024.0)));
        grad += chop.grad * chopKeep;
        curve += chop.curve * chopKeep;
        height += chop.value * 0.0038;
    }
    return RepoWaterField(height, grad, curve);
}

float repoFresnelCosines(float cosI, float cosT, float etaI, float etaT) {
    float rs = (etaI * cosI - etaT * cosT) / (etaI * cosI + etaT * cosT);
    float rp = (etaT * cosI - etaI * cosT) / (etaT * cosI + etaI * cosT);
    return 0.5 * (rs * rs + rp * rp);
}

float repoFresnel(float cosI0, float etaI, float etaT) {
    if (etaI == etaT) return 0.0;
    float cosI = clamp(cosI0, 0.0, 1.0);
    float eta = etaI / etaT;
    float sinT2 = eta * eta * (1.0 - cosI * cosI);
    if (sinT2 >= 1.0) return 1.0;
    return repoFresnelCosines(cosI, sqrt(1.0 - sinT2), etaI, etaT);
}

vec3 repoWaterReflect(vec3 rd, vec3 normal, vec3 incident) {
    vec3 reflected = reflect(rd, normal);
    float height = dot(reflected, incident);
    return normalize(reflected + incident * (max(abs(height), 1e-4) - height));
}

vec3 repoAbsorb(vec3 color, float distance) {
    return color * exp(-WATER_ABSORPTION * max(distance, 0.0));
}

vec3 repoPlaneDifferential(vec3 rd, vec3 dr, float distance, vec3 n, vec3 dOrigin) {
    float nd = dot(n, rd);
    float dn = dot(n, dr);
    float den = (nd < 0.0 ? -1.0 : 1.0) * sqrt(nd * nd + 0.25 * dn * dn + 1e-12);
    vec3 q = dOrigin + distance * dr;
    float qn = dot(n, q);
    return q - n * qn - (rd - n * nd) * (qn / den);
}

const int WATER_COLUMNS = 6;
const int WATER_ROWS = 3;
const int WATER_SHEETS = 16;
const int WATER_ATLAS_Y = 1;
const float WATER_MAP_HALF_WIDTH = 1.64;

int waterAtlasTile(ivec2 size) {
    int reserve = size.x >= 240 && size.y >= 166 ? 192 : 64;
    return clamp(min((size.x - reserve) / WATER_COLUMNS, (size.y - ADAPT_ROWS - WATER_ATLAS_Y) / WATER_ROWS), 1, 96);
}

ivec2 waterAtlasOrigin(int sheet, int tile) {
    return ivec2(sheet % WATER_COLUMNS, sheet / WATER_COLUMNS) * tile + ivec2(0, WATER_ATLAS_Y);
}

vec2 waterAtlasWorld(int sheet, ivec2 px, int tile) {
    vec2 f = (vec2(px) - 0.5) / max(float(tile - 2), 1.0);
    float edge = sheet == 3 || sheet == 4 ? 6.64 : WATER_MAP_HALF_WIDTH;
    return vec2(mix(-WATER_MAP_HALF_WIDTH, edge, f.x),
                START + (float(sheet) + f.y) * BAY);
}

vec2 waterAtlasCoord(vec2 xz, int tile) {
    float segment = clamp((xz.y - START) / BAY, 0.0, float(WATER_SHEETS) - 0.0001);
    int sheet = int(segment);
    float edge = sheet == 3 || sheet == 4 ? 6.64 : WATER_MAP_HALF_WIDTH;
    vec2 f = vec2(clamp((xz.x + WATER_MAP_HALF_WIDTH) / (edge + WATER_MAP_HALF_WIDTH), 0.0, 1.0), fract(segment));
    return vec2(waterAtlasOrigin(sheet, tile)) + 1.0 + f * float(tile - 2);
}

vec2 galleryWorldXZ(vec2 xz) {
    return vec2(9.5 - xz.x, 53.0 + xz.y);
}

vec3 galleryWorld(vec3 p) {
    return vec3(9.5 - p.x, 4.0 + p.y, 53.0 + p.z);
}

vec3 galleryLocal(vec3 world) {
    return vec3(9.5 - world.x, world.y - 4.0, world.z - 53.0);
}

const ivec3 VOXEL_GRID_OFFSET = ivec3(9, 4, 53);

vec3 galleryGrid(vec3 p) {
    return vec3(0.5 - p.x, p.yz);
}

ivec3 galleryCell(vec3 p) {
    return ivec3(floor(galleryGrid(p))) + VOXEL_GRID_OFFSET;
}

vec3 clampedSurfacePoint(vec3 point, vec3 normal, vec3 cell, bool snap) {
    vec3 world = galleryWorld(point);
    vec3 outward = vec3(-normal.x, normal.yz);
    vec3 plane = snap ? cell + max(outward, 0.0) : world;
    return galleryLocal(mix(clamp(world, cell + 0.0001, cell + 0.9999), plane, greaterThan(abs(normal), vec3(0.5))));
}

uint repoMix32(uint value) {
    uint h = (value ^ (value >> 16u)) * 0x7feb352du;
    h = (h ^ (h >> 15u)) * 0x846ca68bu;
    return h ^ (h >> 16u);
}

struct RepoCeramicGrid {
    int size;
    uint seed;
    float mean;
    float scale;
};

float repoCeramicValue(ivec2 ij, RepoCeramicGrid grid) {
    int index = (ij.x % grid.size) + (ij.y % grid.size) * grid.size;
    uint word = repoMix32(grid.seed + uint(index + 1) * 0x9e3779b1u);
    return (float(word >> 24u) - grid.mean) * grid.scale;
}

vec3 repoCeramicField(vec2 uv, RepoCeramicGrid grid) {
    vec2 q = fract(uv) * float(grid.size);
    ivec2 i = ivec2(floor(q));
    vec2 f = fract(q);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    vec2 du = 30.0 * f * f * (f - 1.0) * (f - 1.0);
    float a = repoCeramicValue(i, grid);
    float b = repoCeramicValue(i + ivec2(1, 0), grid);
    float c = repoCeramicValue(i + ivec2(0, 1), grid);
    float d = repoCeramicValue(i + ivec2(1, 1), grid);
    float lower = mix(a, b, u.x);
    float upper = mix(c, d, u.x);
    return vec3(mix(lower, upper, u.y), mix(b - a, d - c, u.y) * du.x, (upper - lower) * du.y);
}

const float REPO_BEVEL_WIDTH = 0.075;
const float REPO_BEVEL_SLOPE = 0.2;

vec2 repoBevelIntegral(float q, float edge) {
    float center = fract(q) - 0.5;
    float t = clamp((abs(center) - (edge - REPO_BEVEL_WIDTH)) / REPO_BEVEL_WIDTH, 0.0, 1.0);
    float t2 = t * t;
    float t3 = t2 * t;
    return vec2(REPO_BEVEL_WIDTH * t3 * (1.0 - 0.5 * t),
        (2.0 * floor(q) + 1.0) * REPO_BEVEL_WIDTH * (13.0 / 35.0) +
        sign(center) * REPO_BEVEL_WIDTH * t3 * t2 * (1.8 - 2.0 * t + (4.0 / 7.0) * t2));
}

struct RepoBevel {
    float mean;
    float moment;
    float coverage;
    float envelope;
    float derivative;
};

RepoBevel repoBevelProfile(float u, float halfWidth, float joint) {
    float x = u - 0.5;
    float edge = (1.0 - joint) * 0.5;
    float fade = clamp((abs(x) - (edge - 2.0 * REPO_BEVEL_WIDTH)) / REPO_BEVEL_WIDTH, 0.0, 1.0);
    vec2 integral = repoBevelIntegral(u + halfWidth, edge) - repoBevelIntegral(u - halfWidth, edge);
    float invWidth = 0.5 / halfWidth;
    float coverage = max(0.0, min(u + halfWidth, 0.5 + edge) - max(u - halfWidth, 0.5 - edge)) * invWidth;
    return RepoBevel(integral.x * REPO_BEVEL_SLOPE * invWidth,
        integral.y * REPO_BEVEL_SLOPE * REPO_BEVEL_SLOPE * invWidth, coverage,
        1.0 - fade * fade * (3.0 - 2.0 * fade), (-sign(x) * 6.0 * fade * (1.0 - fade)) / REPO_BEVEL_WIDTH);
}

vec4 repoCeramicDetail(vec2 uv, vec2 halfWidth) {
    RepoCeramicGrid fine = RepoCeramicGrid(16, 0x4d617465u, 132.38671875, 0.003864384264710322);
    RepoCeramicGrid coarse = RepoCeramicGrid(4, 0x476c617au, 154.6875, 0.0053583389149363695);
    const float joint = 0.05;
    vec3 n = repoCeramicField(uv, fine);
    float c = repoCeramicField(uv, coarse).x;
    RepoBevel a = repoBevelProfile(uv.x, halfWidth.x, joint);
    RepoBevel b = repoBevelProfile(uv.y, halfWidth.y, joint);
    float dx = (n.y * a.envelope + n.x * a.derivative / float(fine.size)) * b.envelope;
    float dy = (n.z * b.envelope + n.x * b.derivative / float(fine.size)) * a.envelope;
    const float bump = 0.0015;
    vec2 slope = vec2(a.mean * b.coverage, b.mean * a.coverage) - vec2(dx, dy) * bump;
    float moment = a.moment * b.coverage + b.moment * a.coverage + (dx * dx + dy * dy) * bump * bump;
    return vec4(slope, c, moment);
}

vec2 repoMaterialUv(vec3 p, vec3 n) {
    vec3 an = abs(n);
    return mix(mix(p.xy, p.zy, step(0.5, an.x)), p.xz, step(0.5, an.y));
}

mat2x3 repoSurfaceBasis(vec3 n) {
    return mat2x3(abs(n.x) > 0.5 ? vec3(0, 0, 1) : vec3(1, 0, 0),
        abs(n.y) > 0.5 ? vec3(0, 0, 1) : vec3(0, 1, 0));
}

float repoLineCoverage(float u, float halfFootprint, float line) {
    float h = max(halfFootprint, 1e-5);
    if (h >= 0.5) return line;
    float x = abs(fract(u + 0.5) - 0.5);
    float edge = h + 0.5 * line;
    float width = 2.0 * h;
    float nearest = clamp(edge - x, 0.0, min(width, line));
    float neighbor = max(edge + x - 1.0, 0.0);
    float coverage = min((nearest + neighbor) / width, 1.0);
    return mix(coverage, line, smoothstep(0.125, 0.5, h));
}

struct RepoMaterial {
    vec3 albedo;
    float roughness;
    vec3 normal;
    float specular;
};

RepoMaterial repoCeramicMaterial(vec2 q, vec2 halfTile, vec3 n, vec4 detail) {
    const float joint = 0.05;
    const vec3 groutColor = vec3(0.3, 0.28, 0.25);
    const vec3 base = vec3(0.95, 0.94, 0.92);
    float uvHalf = max(halfTile.x, halfTile.y);
    float gx = repoLineCoverage(q.x, halfTile.x, joint);
    float gy = repoLineCoverage(q.y, halfTile.y, joint);
    float grout = 1.0 - (1.0 - gx) * (1.0 - gy);
    float tileFade = (1.0 - smoothstep(0.35, 0.5, min(halfTile.x, halfTile.y))) / (1.0 + 48.0 * uvHalf * uvHalf);
    vec3 randomized = vec3(0.5);
    if (tileFade > 0.0) {
        uvec3 hash = repoPcg3d(uvec3(uvec2(ivec2(floor(q))), 0x85ebca6bu));
        randomized = vec3(repoU01(hash.x), repoU01(hash.y), repoU01(hash.z));
    }
    vec3 color = base;
    color *= (1.0 + 0.016 * (randomized.z - 0.5) * tileFade) * (1.0 + 0.008 * detail.z);
    vec2 flip = mix(vec2(1.0), vec2(-1.0), lessThan(randomized.yz, vec2(0.5)));
    vec2 slope = detail.xy * flip;
    float rough = 0.1 + detail.z * 0.02 + 0.025 * (randomized.y - 0.5) * tileFade;
    float variance = 0.5 * max(0.0, detail.w - dot(slope, slope));
    float filteredRough = pow(rough * rough * rough * rough + variance, 0.25);
    return RepoMaterial(mix(color, groutColor, grout), clamp(filteredRough, 0.045, 0.95),
        normalize(n + repoSurfaceBasis(n) * slope), 1.0 - grout);
}


ivec2 voxelAtlasOrigin(ivec2 size) {
    return ivec2(max(REPO_ATLAS_STATE.x + 1, WATER_COLUMNS * waterAtlasTile(size)), 0);
}

bool voxelAtlasFits(ivec2 size, ivec2 origin) {
    return all(greaterThanEqual(size - origin, ivec2(64, 16)));
}

ivec2 giAtlasOrigin(ivec2 size) {
    return voxelAtlasOrigin(size) + ivec2(0, 16);
}

ivec2 giAtlasAvailable(ivec2 size) {
    if (!voxelAtlasFits(size, voxelAtlasOrigin(size))) return ivec2(0);
    return max(size - giAtlasOrigin(size) - ivec2(0, ADAPT_ROWS), ivec2(0));
}

const int NATIVE_GI_SLOTS = 5050;
const int GI_OCCLUSION = 4;
const int GI_SOURCE = GI_OCCLUSION + 1;
const int GI_START = GI_SOURCE + 1;
const int GI_BOUNCES = 12;
const int GI_ITERATIONS = 192;
const int GI_PUBLISH = GI_START + GI_ITERATIONS;
const int GI_VISIBLE = GI_START + GI_BOUNCES;
const int GI_SETTLED = GI_VISIBLE + 32;
const int NATIVE_GI_REVISION = 270;
const int NATIVE_GI_NEAR_ROWS = 42 * 8;
const int NATIVE_GI_FAR_ROWS = 51 * 10 + 42 * 2;
const int NATIVE_GI_ROWS = 6 * (NATIVE_GI_NEAR_ROWS + NATIVE_GI_FAR_ROWS);
const vec3 NATIVE_GI_PREVIEW = vec3(0.044, 0.056, 0.058);
const int NATIVE_GI_DIRECTORY_TEXELS = (NATIVE_GI_ROWS + 3) / 4;
const int NATIVE_GI_AO_TEXELS = (NATIVE_GI_SLOTS + 3) / 4;

int nativeGiWidth(ivec2 size) {
    return 3 * (min(size.x, 384) / 3);
}

int nativeGiHeaderHeight(int width) {
    return 1 + (NATIVE_GI_DIRECTORY_TEXELS + NATIVE_GI_AO_TEXELS) / width;
}

int nativeGiTileRows(int slots, int width) {
    int columns = width / 3;
    return 3 * ((slots + columns - 1) / columns);
}

ivec2 nativeGiStorage(ivec2 size) {
    int width = nativeGiWidth(size);
    if (width < 3) return ivec2(0);
    int patchRows = max(0, size.y - nativeGiHeaderHeight(width));
    if (patchRows >= nativeGiTileRows(NATIVE_GI_SLOTS, width)) return ivec2(NATIVE_GI_SLOTS, 0);
    int columns = width / 3;
    int fullRows = max(0, patchRows * width - NATIVE_GI_SLOTS) / (8 * columns);
    int full = fullRows * columns;
    int centers = min(NATIVE_GI_SLOTS - full, (patchRows - fullRows * 3) * width);
    return ivec2(full, centers);
}

int nativeGiHeight(ivec2 size) {
    int width = nativeGiWidth(size);
    if (width < 3) return 0;
    ivec2 storage = nativeGiStorage(size);
    return nativeGiHeaderHeight(width) + nativeGiTileRows(storage.x, width)
        + (storage.y + width - 1) / width;
}

int nativeGiRow(ivec3 cell, int direction) {
    if (any(lessThan(cell, ivec3(2, 0, 2))) || any(greaterThan(cell, ivec3(11, 9, 94)))) return -1;
    if (cell.z >= 53 && cell.y >= 2) {
        return direction * NATIVE_GI_NEAR_ROWS + (cell.z - 53) * 8 + cell.y - 2;
    }
    int row = cell.z < 53 ? (cell.z - 2) * 10 + cell.y : 510 + (cell.z - 53) * 2 + cell.y;
    return 6 * NATIVE_GI_NEAR_ROWS + direction * NATIVE_GI_FAR_ROWS + row;
}

int nativeGiBitCount(uint bits) {
    bits -= (bits >> 1u) & 0x55555555u;
    bits = (bits & 0x33333333u) + ((bits >> 2u) & 0x33333333u);
    bits = (bits + (bits >> 4u)) & 0x0f0f0f0fu;
    return int((bits * 0x01010101u) >> 24u);
}

ivec2 nativeGiOrigin(int width, int slot) {
    int columns = width / 3;
    return ivec2(slot % columns * 3, nativeGiHeaderHeight(width) + slot / columns * 3);
}

int nativeGiIndex(sampler2D atlas, ivec2 offset, int width, ivec3 cell, int direction) {
    int row = nativeGiRow(cell, direction);
    if (row < 0) return -1;
    int address = 1 + row / 4;
    vec4 entry = texelFetch(atlas, offset + ivec2(address % width, address / width), 0);
    uint packed = uint(entry[row & 3]);
    uint bit = 1u << uint(cell.x - 2);
    uint mask = packed & 1023u;
    if ((mask & bit) == 0u) return -1;
    return int(packed >> 10u) + nativeGiBitCount(mask & (bit - 1u));
}

int nativeGiDirection(vec3 n) {
    if (abs(n.x) > 0.5) return n.x > 0.0 ? 0 : 1;
    if (abs(n.y) > 0.5) return n.y > 0.0 ? 2 : 3;
    return n.z > 0.0 ? 4 : 5;
}

float nativeGiOcclusion(sampler2D atlas, ivec2 offset, int width, int slot, vec2 axes) {
    int address = 1 + NATIVE_GI_DIRECTORY_TEXELS + slot / 4;
    vec4 packed = texelFetch(atlas, offset + ivec2(address % width, address / width), 0);
    uint mask = uint(packed[slot % 4]);
    vec2 f = fract(axes);
    vec4 d = vec4(f.x, 1.0 - f.x, f.y, 1.0 - f.y);
    vec4 edge = (1.0 - d) * (1.0 - d) * (1.0 + 2.0 * d);
    bvec4 side = notEqual(uvec4(mask) & uvec4(1,2,4,8), uvec4(0));
    bvec4 corner = notEqual(uvec4(mask) & uvec4(16,32,64,128), uvec4(0));
    vec4 t = (1.0 - 0.2 * mix(vec4(0), edge, side))
           * (1.0 - 0.2 * mix(vec4(0), edge.xyxy*edge.zzww, corner));
    return t.x*t.y*t.z*t.w;
}

bool nativeGiSample(sampler2D atlas, ivec2 offset, ivec2 available, vec3 world, vec3 normal, out vec3 irradiance, out float ambientOcclusion) {
    int width = nativeGiWidth(available);
    irradiance = vec3(0);
    ambientOcclusion = 1.0;
    ivec2 storage = nativeGiStorage(available);
    int capacity = storage.x + storage.y;
    if (capacity < 1) return false;
    vec2 state = texelFetch(atlas, offset, 0).xw;
    if (state.y != float(NATIVE_GI_REVISION)) return false;
    int direction = nativeGiDirection(normal);
    ivec3 cell = ivec3(floor(world - 0.002 * normal));
    int slot = nativeGiIndex(atlas, offset, width, cell, direction);
    if (slot < 0 || slot >= capacity) return false;
    vec2 axes = direction < 2 ? world.yz : (direction < 4 ? world.xz : world.xy);
    ambientOcclusion = nativeGiOcclusion(atlas, offset, width, slot, axes);
    if (slot >= storage.x) {
        int compact = slot - storage.x;
        int row = nativeGiHeaderHeight(width) + nativeGiTileRows(storage.x, width);
        vec3 light = texelFetch(atlas, offset + ivec2(compact % width, row + compact / width), 0).rgb;
        irradiance = mix(NATIVE_GI_PREVIEW, light, state.x);
        return true;
    }
    vec2 q = fract(axes) + 0.5;
    vec2 f = fract(q);
    vec2 t = f * f * (3.0 - 2.0 * f);
    ivec2 p = offset + nativeGiOrigin(width, slot) + ivec2(q);
    vec4 light = vec4(0.0);
    for (int i = 0; i < 4; ++i) {
        ivec2 step = ivec2(i & 1, i >> 1);
        vec4 tap = texelFetch(atlas, p + step, 0);
        vec2 weight = mix(1.0 - t, t, vec2(step));
        light += vec4(tap.rgb, min(tap.a, 1.0)) * (weight.x * weight.y);
    }
    irradiance = mix(NATIVE_GI_PREVIEW, light.rgb / max(light.a, 0.0001), state.x);
    return true;
}


struct Ray {
    vec3 origin;
    vec3 direction;
    vec3 inv;
};

struct Hit {
    float t;
    vec3 normal;
    int surface;
    ivec3 cell;
};

Ray makeRay(vec3 origin, vec3 direction) {
    vec3 magnitude = max(abs(direction), vec3(1e-20));
    vec3 signs = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), direction));
    return Ray(origin, direction, signs / magnitude);
}

uvec2 columnMask(sampler2D atlas, ivec2 offset, ivec2 xy, int word) {
    vec4 v = texelFetch(atlas, offset + ivec2(xy.x + 16 * word, xy.y), 0);
    uvec4 bits = uvec4(v);
    return bits.xz | (bits.yw << 16u);
}

int firstOccupiedBit(uint bits, int direction) {
    if (direction > 0) {
        uint lsb = bits & (0u - bits);
        return int(floatBitsToUint(float(lsb)) >> 23u) - 127;
    }
    uint upper = bits >> 16u;
    uint halfWord = upper > 0u ? upper : bits;
    return int(floatBitsToUint(float(halfWord)) >> 23u) - 127 + (upper > 0u ? 16 : 0);
}

float voxelTie(float distance) {
    return max(0.000002, abs(distance) * 0.00000024);
}

int voxelSlice(float time, float tie, float origin, float direction, float inverse) {
    if (direction == 0.0) return int(floor(origin));
    float plane = round(origin + time * direction);
    float limit = time > 0.0 ? time + tie : 0.0;
    bool crossed = (plane - origin) * inverse <= limit;
    return int(plane) - int(crossed == (inverse < 0.0));
}

uint voxelBit(int z) {
    return 1u << uint(z & 31);
}

uint columnRange(int z, int direction) {
    int bit = z & 31;
    return direction > 0 ? 0xffffffffu << bit : ~(0xfffffffeu << bit);
}

bool voxelWater(sampler2D atlas, ivec2 offset, ivec3 cell) {
    if (any(lessThan(cell, ivec3(2, 0, 2))) || any(greaterThanEqual(cell, ivec3(12, 10, 95)))) return false;
    return (columnMask(atlas, offset, cell.xy, cell.z >> 5).y & voxelBit(cell.z)) != 0u;
}

vec3 voxelFace(vec3 normals) {
    return normals.x != 0.0 ? vec3(normals.x, 0, 0)
        : normals.y != 0.0 ? vec3(0, normals.y, 0) : vec3(0, 0, normals.z);
}

Hit traceColumns(sampler2D atlas, Ray ray, bool allowWater, bool inWater, float maxDistance, bool skipInitialSolid) {
    Hit miss = Hit(FAR, vec3(0.0), SKY, ivec3(0));
    vec3 origin = galleryGrid(ray.origin);
    vec3 direction = vec3(-ray.direction.x, ray.direction.yz);
    vec3 inv = vec3(-ray.inv.x, ray.inv.yz);
    const ivec3 lower = ivec3(2, 0, 2) - VOXEL_GRID_OFFSET;
    const ivec3 upper = ivec3(12, 10, 95) - VOXEL_GRID_OFFSET;
    vec3 a = (vec3(lower) - origin) * inv;
    vec3 b = (vec3(upper) - origin) * inv;
    bvec3 parallel = equal(direction, vec3(0.0));
    vec3 entry = min(a, b);
    vec3 exit = max(a, b);
    if (any(parallel)) {
        vec3 inside = vec3(greaterThanEqual(origin, vec3(lower))) * vec3(lessThan(origin, vec3(upper)));
        entry = mix(entry, vec3(-FAR), parallel);
        exit = mix(exit, FAR * inside, parallel);
    }
    float t = max(0.0, max(entry.x, max(entry.y, entry.z)));
    float end = min(maxDistance, min(exit.x, min(exit.y, exit.z)));
    if (t >= end) return miss;

    ivec3 dir = 2 * ivec3(greaterThan(inv, vec3(0.0))) - 1;
    float tie = voxelTie(t);
    vec3 normal = -vec3(dir) * vec3(lessThanEqual(abs(entry - t), vec3(tie)));
    ivec2 xy = t == 0.0 ? ivec2(floor(origin.xy)) : ivec2(
        voxelSlice(t, tie, origin.x, direction.x, inv.x), voxelSlice(t, tie, origin.y, direction.y, inv.y));
    ivec2 front = ivec2(greaterThan(dir.xy, ivec2(0)));
    vec2 edge = (vec2(xy + front) - origin.xy) * inv.xy;
    edge = mix(edge, vec2(FAR), parallel.xy);
    ivec2 size = textureSize(atlas, 0);
    ivec2 offset = voxelAtlasOrigin(size);
    if (!voxelAtlasFits(size, offset)) return miss;
    bool initial = skipInitialSolid && t == 0.0 && all(equal(normal, vec3(0.0)));
    bool skipSolid = false;
    uint solidMask = inWater ? 0u : 0xffffffffu;
    uint waterMask = inWater || allowWater ? 0xffffffffu : 0u;

    int word = -1;
    uint range = 0u;
    for (int i = 0; i < 24; ++i) {
        if (any(lessThan(xy, lower.xy)) || any(greaterThanEqual(xy, upper.xy))) break;
        float boundary = min(end, min(edge.x, edge.y));
        float boundaryTie = voxelTie(boundary);
        float cutoff = boundary - boundaryTie;
        ivec2 worldXY = xy + VOXEL_GRID_OFFSET.xy;
        int voxelZ = 0;
        if (word < 0) {
            voxelZ = clamp(voxelSlice(t, tie, origin.z, direction.z, inv.z) + VOXEL_GRID_OFFSET.z, 0, 95);
            word = voxelZ >> 5;
            range = parallel.z ? voxelBit(voxelZ) : columnRange(voxelZ, dir.z);
        }
        int baseZ = word * 32 - VOXEL_GRID_OFFSET.z;
        uvec2 levels = columnMask(atlas, offset, worldXY, word);
        if (initial) {
            skipSolid = !inWater && (levels.x & voxelBit(voxelZ)) != 0u;
            initial = false;
        }
        bool pastColumn = false;
        if (skipSolid) {
            uint open = ~levels.x & range;
            if (open != 0u) {
                int bit = firstOccupiedBit(open, dir.z);
                float z = float(baseZ + bit + int(dir.z < 0));
                float opened = parallel.z ? t : (z - origin.z) * inv.z;
                pastColumn = opened >= cutoff;
                if (!pastColumn) {
                    skipSolid = false;
                    range &= columnRange(bit, dir.z);
                }
            } else {
                range = 0u;
            }
        }
        uint occupied = ((levels.x & solidMask) | (levels.y & waterMask)) ^ ~solidMask;
        uint bits = pastColumn ? 0u : occupied & range;
        if (bits != 0u) {
            int bit = firstOccupiedBit(bits, dir.z);
            float z = float(baseZ + bit + int(dir.z < 0));
            float frontT = parallel.z ? -FAR : (z - origin.z) * inv.z;
            float hitT = max(t, frontT);
            if (hitT < cutoff || (hitT == 0.0 && boundary > 0.0)) {
                vec3 normals = frontT > t + tie ? vec3(0, 0, -dir.z) : normal;
                if (abs(frontT - t) <= tie) normals.z = float(-dir.z);
                vec3 n = voxelFace(normals);
                if (all(equal(n, vec3(0.0)))) {
                    vec3 slope = abs(direction);
                    int axis = slope.x >= max(slope.y, slope.z) ? 0 : slope.y >= slope.z ? 1 : 2;
                    n[axis] = float(-dir[axis]);
                }
                uint mask = voxelBit(bit);
                ivec3 cell = ivec3(worldXY, word * 32 + bit);
                bool exitsWater = inWater && (levels.x & mask) == 0u;
                bool entersWater = !inWater && allowWater && (levels.y & mask) != 0u;
                if (exitsWater) {
                    ivec3 waterCell = cell + ivec3(n);
                    if (dot(abs(normals), vec3(1.0)) > 1.5 && !voxelWater(atlas, offset, waterCell)) {
                        waterCell = cell + ivec3(normals);
                        for (int axis = 0; axis < 3; ++axis) {
                            if (normals[axis] == 0.0) continue;
                            vec3 side = vec3(0.0);
                            side[axis] = normals[axis];
                            ivec3 neighbor = cell + ivec3(side);
                            if (voxelWater(atlas, offset, neighbor)) {
                                n = side;
                                waterCell = neighbor;
                                break;
                            }
                        }
                    }
                    cell = waterCell;
                    n = -n;
                }
                return Hit(max(hitT, 0.00001), vec3(-n.x, n.yz), exitsWater || entersWater ? WATER : SOLID,
                    cell);
            }
        } else if (!pastColumn && !parallel.z) {
            int nextWord = word + dir.z;
            float nextT = (float(32 * max(word, nextWord) - VOXEL_GRID_OFFSET.z) - origin.z) * inv.z;
            if (uint(nextWord) < 3u && nextT < cutoff) {
                word = nextWord;
                range = 0xffffffffu;
                continue;
            }
        }

        word = -1;
        t = boundary;
        if (t >= end) break;
        tie = boundaryTie;
        bvec2 crossed = lessThanEqual(edge, vec2(t + tie));
        ivec2 step = dir.xy * ivec2(crossed);
        xy += step;
        edge = mix(edge, (vec2(xy + front) - origin.xy) * inv.xy, crossed);
        normal = vec3(-vec2(step), 0.0);
    }
    return miss;
}

Hit traceColumns(sampler2D atlas, Ray ray, bool allowWater, bool inWater, float maxDistance) {
    return traceColumns(atlas, ray, allowWater, inWater, maxDistance, false);
}

Hit traceGallery(sampler2D atlas, Ray ray, bool allowWater, float maxDistance) {
    return traceColumns(atlas, ray, allowWater, false, maxDistance);
}

bool waterAt(sampler2D atlas, vec3 p) {
    ivec3 cell = galleryCell(p);
    ivec2 size = textureSize(atlas, 0);
    ivec2 offset = voxelAtlasOrigin(size);
    return voxelAtlasFits(size, offset) && voxelWater(atlas, offset, cell);
}

float postOverlap(float lower, float upper, float width) {
    float phase = mod(lower, BAY);
    float span = upper - lower;
    return max(min(width - phase, phase + span), phase + span - BAY);
}

float facadeShadow(vec3 p, vec3 sun, float margin, float spread) {
    if (sun.x >= 0.0 || p.x < FACADE_EDGE) return sun.x < 0.0 ? 0.0 : -1.0;
    float exitTime = (FACADE_EDGE - p.x) / sun.x;
    float exitZ = p.z + sun.z * exitTime;
    if (p.y < 0.0 || p.y > ROOF || p.x > INNER_WALL || p.z >= 32.0 || exitZ < 4.0 || sun.y <= 0.0 || sun.z >= 0.0) {
        return -1.0;
    }
    float tolerance = margin + spread * exitTime;
    float roof = p.y + sun.y * exitTime - ROOF;
    if (roof > tolerance) return 1.0;
    float facadeEntry = max(0.0, (-POOL_EDGE - p.x) / sun.x);
    float overlap = max(roof, postOverlap(exitZ, p.z + sun.z * facadeEntry, 2.0));
    if (overlap > tolerance) return 1.0;
    if (p.x > 2.5) {
        float innerEntry = max(0.0, (3.5 - p.x) / sun.x);
        float innerExit = (2.5 - p.x) / sun.x;
        overlap = max(overlap, postOverlap(p.z + sun.z * innerExit, p.z + sun.z * innerEntry, 1.0));
    }
    return abs(overlap) > tolerance ? float(overlap > 0.0) : -1.0;
}

bool opaqueAt(sampler2D atlas, ivec2 offset, ivec3 cell) {
    if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, ivec3(16, 16, 128)))) return false;
    uint bits = columnMask(atlas, offset, cell.xy, cell.z >> 5).x;
    return (bits & (1u << uint(cell.z & 31))) != 0u;
}

float sourceAo(sampler2D atlas, vec3 p, vec3 normal) {
    ivec2 offset = voxelAtlasOrigin(textureSize(atlas, 0));
    vec3 wp = galleryWorld(p);
    ivec3 n = ivec3(-normal.x, normal.yz);
    ivec3 cell = ivec3(floor(wp - 0.004 * vec3(n)));
    ivec3 face = cell + n;
    ivec3 u = n.x != 0 ? ivec3(0, 1, 0) : ivec3(1, 0, 0);
    ivec3 v = n.z != 0 ? ivec3(0, 1, 0) : ivec3(0, 0, 1);
    vec2 uv = vec2(dot(wp - vec3(cell), vec3(u)), dot(wp - vec3(cell), vec3(v)));
    vec2 side = sign(uv - 0.5);
    vec2 strength = 1.0 - smoothstep(vec2(0.0), vec2(0.5), min(uv, 1.0 - uv));
    ivec3 su = u * int(side.x);
    ivec3 sv = v * int(side.y);
    bool a = opaqueAt(atlas, offset, face + su);
    bool b = opaqueAt(atlas, offset, face + sv);
    bool c = !a && !b && opaqueAt(atlas, offset, face + su + sv);
    return (1.0 - 0.2 * float(a) * strength.x)
         * (1.0 - 0.2 * float(b) * strength.y)
         * (1.0 - 0.2 * float(c) * strength.x * strength.y);
}

vec3 causticCovariance(vec2 a) {
    return vec3(a.x * a.x, a.x * a.y, a.y * a.y);
}

vec3 positiveCovariance(vec3 covariance) {
    float mean = (covariance.x + covariance.z) * 0.5;
    float radius = length(vec2((covariance.x - covariance.z) * 0.5, covariance.y));
    if (mean >= radius) return covariance;
    if (mean <= -radius) return vec3(0.0);
    return (covariance - vec3(mean - radius, 0.0, mean - radius)) * ((mean + radius) / (2.0 * radius));
}

vec3 photonFootprintCovariance(mat2 lattice, vec3 minimum) {
    vec3 covariance = 0.25 * (causticCovariance(lattice[0]) + causticCovariance(lattice[1]));
    return covariance + positiveCovariance(minimum - covariance);
}

mat2 photonFootprintShape(mat2 lattice, vec3 covariance) {
    float root = sqrt(max(covariance.x * covariance.z - covariance.y * covariance.y, 0.0));
    mat2 shape = mat2(covariance.x + root, covariance.y, covariance.y, covariance.z + root) *
        (2.0 * inversesqrt(covariance.x + covariance.z + 2.0 * root));
    mat2 aligned = shape * mat2(lattice[0], lattice[1] * sign(determinant(lattice)));
    vec2 turn = vec2(aligned[0].x + aligned[1].y, aligned[0].y - aligned[1].x);
    float size2 = dot(turn, turn);
    if (size2 <= 1e-14) return shape;
    vec2 c = turn * inversesqrt(size2);
    return shape * mat2(c.x, c.y, -c.y, c.x);
}

mat2 photonFootprint(mat2 lattice, vec3 minimum) {
    return photonFootprintShape(lattice, photonFootprintCovariance(lattice, minimum));
}

mat2 photonAdjugate(mat2 frame) {
    return mat2(frame[1].y, -frame[0].y, -frame[1].x, frame[0].x);
}

bool validPhotonArea(float area) {
    return area >= 1e-9 && area < 1e9;
}

int waterAtlasEnd(ivec2 size) {
    return WATER_ATLAS_Y + WATER_ROWS * waterAtlasTile(size);
}

/* FastAtmosphere, Copyright (c) 2024 Felix Westin.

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
const float REPO_ATMOS_RADIUS = 6371000.0;
const float REPO_ATMOS_HEIGHT = 100000.0;
const vec3 REPO_ATMOS_RAYLEIGH = vec3(5.802e-6, 13.558e-6, 33.1e-6);
const vec3 REPO_ATMOS_MIE = vec3(3.996e-6);
const vec3 REPO_ATMOS_MIE_TINT = vec3(0.95, 0.85, 0.75);
const vec3 REPO_ATMOS_OZONE = vec3(0.65e-6, 1.881e-6, 0.085e-6);

const vec3 SKY_ATMOS_ORIGIN = vec3(9.2, 1805.3, 75.6);

vec2 repoAtmosSphereRoots(float b, float c) {
    float disc = b * b - c;
    if (disc < 0.0) return vec2(-1.0);
    float root = sqrt(disc);
    float q = -b - (b >= 0.0 ? root : -root);
    if (abs(q) < 1e-8) return vec2(0.0);
    float other = c / q;
    return vec2(min(q, other), max(q, other));
}

vec2 repoAtmosSphere(vec3 p, vec3 dir, float alt) {
    float b = dot(p, dir) + REPO_ATMOS_RADIUS * dir.y;
    float c = dot(p, p) + 2.0 * REPO_ATMOS_RADIUS * (p.y - alt) - alt * alt;
    return repoAtmosSphereRoots(b, c);
}

vec3 repoAtmosLightTransmission(float elevation, float density, float ozone) {
    float amount = exp(-clamp(elevation + 0.05, 0.0, 1.0) * 40.0)
        + exp(-clamp(elevation + 0.5, 0.0, 1.0) * 5.0) * 0.4
        + pow(clamp(1.0 - elevation, 0.0, 1.0), 2.0) * 0.02 + 0.002;
    return exp(-(REPO_ATMOS_RAYLEIGH + REPO_ATMOS_MIE + REPO_ATMOS_OZONE * ozone) * amount * density * 1e6);
}

float repoAtmosPhaseR(float mu) {
    return (1.0 + mu * mu) * 0.06;
}

float repoAtmosPhaseM(float mu, float g0) {
    float g = min(g0, 0.9381);
    float k = 1.55 * g - 0.55 * g * g * g;
    float d = 1.0 - k * mu;
    return (1.0 - k * k) / (12.57 * d * d);
}

struct RepoAtmosPath {
    float depth;
    float density;
};

RepoAtmosPath repoAtmosSkyPath(vec3 origin, vec3 dir) {
    vec3 p = vec3(origin.x, max(origin.y, 1.0), origin.z);
    vec2 atmosphere = repoAtmosSphere(p, dir, REPO_ATMOS_HEIGHT);
    if (atmosphere.y < 0.0) return RepoAtmosPath(0.0, 0.0);
    float reach = atmosphere.y - max(0.0, atmosphere.x);
    float altitude = p.y / REPO_ATMOS_HEIGHT;
    float bias = pow(1.0 - 1.0 / (2.0 + reach * reach * 1e-12), 1.0 + altitude * 10.0);
    return RepoAtmosPath(reach, bias);
}

vec3 repoCoverAtmosRadiance(RepoAtmosPath path, vec3 dir) {
    vec3 source = SUN_SOURCE * repoAtmosLightTransmission(SUN_WORLD_DIRECTION.y, path.density, 5.0);
    float r = path.density * path.density;
    float m = r * r * path.density;
    vec3 R = (1.0 - exp(-path.depth * r * REPO_ATMOS_RAYLEIGH / 2.5)) * 2.5;
    vec3 M = (1.0 - exp(-path.depth * m * REPO_ATMOS_MIE / 0.5)) * 0.5;
    float mu = dot(dir, SUN_WORLD_DIRECTION);
    float phaseR = repoAtmosPhaseR(mu);
    float phaseM = repoAtmosPhaseM(mu, 0.88);
    vec3 rayleigh = phaseR * (source + source * 0.3) + 2e-7 * phaseR;
    vec3 mie = (phaseM * source + phaseR * 0.3 * source + 2e-7 * phaseR) * REPO_ATMOS_MIE_TINT;
    return (mie * M + rayleigh * R) * 0.23;
}

const float SKY_CLOUD_FRACTION = 0.5;
const float SKY_PITCH_MIN = -0.04;
const float SKY_PITCH_SPAN = TAU * 0.25 - SKY_PITCH_MIN;

const float CAUSTIC_SIDE_START = 13.0;
const float CAUSTIC_SIDE_SEGMENT = 4.0;
const int CAUSTIC_SIDE_COLUMNS = 7;
const int CAUSTIC_SIDE_COUNT = 5;

int sideCausticTile(ivec2 size, int waterTile) {
    int width = size.x - WATER_COLUMNS * waterTile;
    return min(72, min(width / CAUSTIC_SIDE_COLUMNS, size.y / CAUSTIC_SIDE_COUNT));
}

int causticPlaneIndex(vec3 p, vec3 n) {
    if (n.x < -0.5) {
        if (abs(p.x - 2.5) < 0.001) return 0;
        if (abs(p.x - 6.5) < 0.001) return 1;
        if (abs(p.x - 1.5) < 0.001 && p.y < 0.0) return 2;
    }
    if (n.y < -0.5 && p.x >= 1.5 && p.x <= 6.5) {
        if (abs(p.y - 3.0) < 0.001) return 3;
        if (abs(p.y - 5.0) < 0.001) return 4;
    }
    return -1;
}

vec2 sideCausticCoord(vec3 p, int plane, int tile, int waterTile) {
    float segment = clamp((p.z - CAUSTIC_SIDE_START) / CAUSTIC_SIDE_SEGMENT,
        0.0, float(CAUSTIC_SIDE_COLUMNS) - 0.0001);
    ivec2 index = ivec2(int(segment), plane);
    float across = plane >= 3 ? (p.x - 1.5) / 5.0 : (plane == 2 ? (p.y + 3.0) / 3.0 : p.y / 5.0);
    vec2 f = vec2(clamp(across, 0.0, 1.0), fract(segment));
    return vec2(WATER_COLUMNS * waterTile, 0) + vec2(index * tile) + 1.0 + f * float(tile - 2);
}


const vec2 FRONT_CAUSTIC_Z = vec2(28.0, 32.0);
const vec2 FRONT_CAUSTIC_ORIGIN = vec2(2.5, 0.0);
const vec2 FRONT_CAUSTIC_EXTENT = vec2(1.0, 5.0);

int frontCausticPlane(vec3 point, vec3 normal) {
    vec2 view = (point.xy - FRONT_CAUSTIC_ORIGIN) / FRONT_CAUSTIC_EXTENT;
    if (normal.z > -0.5 || any(lessThan(view, vec2(-0.001))) || any(greaterThan(view, vec2(1.001)))) return -1;
    if (abs(point.z - FRONT_CAUSTIC_Z.x) < 0.001) return 0;
    if (abs(point.z - FRONT_CAUSTIC_Z.y) < 0.001) return 1;
    return -1;
}

bool frontCausticFits(ivec2 size, int tile) {
    return tile >= 4 && (CAUSTIC_SIDE_COUNT + 1) * tile <= size.y;
}

int skyAtlasRow(int water, int side) {
    return max(WATER_ATLAS_Y + WATER_ROWS * water, (CAUSTIC_SIDE_COUNT + 1) * side);
}

ivec2 skyPreviewSize(ivec2 size, int row) {
    int height = clamp(min(size.x / 8, size.y - row - 1), 0, 16);
    return height >= 4 ? ivec2(8 * height, height) : ivec2(0);
}

ivec2 skyHighSize(ivec2 size, int row, ivec2 preview) {
    int height = clamp(min(size.x / 8, size.y - row - preview.y - 1), 0, 192);
    return height > preview.y ? ivec2(8 * height, height) : ivec2(0);
}

ivec2 frontCausticOrigin(int plane, int tile, int waterTile) {
    return ivec2(WATER_COLUMNS * waterTile + plane * tile, CAUSTIC_SIDE_COUNT * tile);
}

vec2 frontCausticCoord(vec3 point, int plane, int tile, int waterTile) {
    vec2 view = clamp((point.xy - FRONT_CAUSTIC_ORIGIN) / FRONT_CAUSTIC_EXTENT, 0.0, 1.0);
    return vec2(frontCausticOrigin(plane, tile, waterTile)) + 1.0 + view * float(tile - 2);
}

struct ExtendedCausticPlane {
    int axis;
    float position;
    vec2 low;
    vec2 high;
};

const int EXTENDED_CAUSTIC_WIDE_COUNT = 5;
const int EXTENDED_CAUSTIC_NARROW_COUNT = 9;
const ExtendedCausticPlane EXTENDED_CAUSTIC_PLANES[14] = ExtendedCausticPlane[](
    ExtendedCausticPlane(0, 6.5, vec2(-13.8, 1.25), vec2(-8.2, 5.0)),
    ExtendedCausticPlane(1, 5.0, vec2(-13.8, 3.0), vec2(-8.2, 6.5)),
    ExtendedCausticPlane(0, 6.5, vec2(2.0, 1.25), vec2(13.5, 5.0)),
    ExtendedCausticPlane(0, 2.5, vec2(3.8, 0.3), vec2(13.5, 4.5)),
    ExtendedCausticPlane(1, 5.0, vec2(2.0, 3.0), vec2(13.5, 6.5)),
    ExtendedCausticPlane(0, 1.5, vec2(-13.95, -1.0), vec2(WINDOW_WATER_Z_MAX + 0.5, 0.0)),
    ExtendedCausticPlane(2, 4.0, vec2(0.4, 2.5), vec2(4.9, 3.5)),
    ExtendedCausticPlane(2, 8.0, vec2(0.4, 2.5), vec2(4.9, 3.5)),
    ExtendedCausticPlane(2, 12.0, vec2(0.4, 2.5), vec2(4.9, 3.5)),
    ExtendedCausticPlane(2, 16.0, vec2(0.4, 2.5), vec2(4.9, 3.5)),
    ExtendedCausticPlane(2, 20.0, vec2(0.4, 2.5), vec2(4.9, 3.5)),
    ExtendedCausticPlane(2, 24.0, vec2(0.4, 2.5), vec2(4.9, 3.5)),
    ExtendedCausticPlane(2, 41.0, vec2(0.0, 1.0), vec2(3.0, 6.0)),
    ExtendedCausticPlane(0, 1.5, vec2(2.2, -1.0), vec2(13.5, 0.0))
);

vec2 extendedCausticUv(vec3 p, int axis) {
    if (axis == 0) return p.zy;
    return axis == 1 ? p.zx : p.yx;
}

vec3 extendedCausticPoint(vec2 at, ExtendedCausticPlane plane) {
    vec2 point = mix(plane.low, plane.high, at);
    if (plane.axis == 0) return vec3(plane.position, point.yx);
    if (plane.axis == 1) return vec3(point.y, plane.position, point.x);
    return vec3(point.yx, plane.position);
}

int extendedCausticPlane(vec3 p, vec3 n) {
    int index = -1;
    if (n.z < -0.5) {
        int z = int(round(p.z));
        if (z == 41) index = 12;
        else if (z >= 4 && z <= 24 && (z & 3) == 0) index = 5 + z / 4;
    } else if (p.z < 13.5) {
        if (n.x < -0.5) {
            if (abs(p.x - 6.5) < 0.001) index = p.z < 0.0 ? 0 : 2;
            else if (abs(p.x - 2.5) < 0.001) index = 3;
            else if (abs(p.x - 1.5) < 0.001) index = p.z < 0.0 ? 5 : 13;
        } else if (n.y < -0.5 && abs(p.y - 5.0) < 0.001) {
            index = p.z < 0.0 ? 1 : 4;
        }
    }
    if (index < 0) return -1;
    ExtendedCausticPlane plane = EXTENDED_CAUSTIC_PLANES[index];
    vec2 uv = extendedCausticUv(p, plane.axis);
    return abs(p[plane.axis] - plane.position) < 0.001 &&
        all(greaterThanEqual(uv, plane.low)) && all(lessThanEqual(uv, plane.high)) ? index : -1;
}

bool extendedCausticFits(ivec2 size, int sideTile, int waterTile) {
    return waterTile >= 4 && sideTile >= 8 && frontCausticFits(size, sideTile) &&
        WATER_COLUMNS * waterTile + (2 + EXTENDED_CAUSTIC_WIDE_COUNT) * sideTile <= size.x;
}

ivec4 extendedCausticRect(int plane, int side, int waterTile) {
    ivec2 origin = frontCausticOrigin(2, side, waterTile);
    int frontHeight = max(4, side / 4);
    int wideHeight = side - frontHeight;
    if (plane < EXTENDED_CAUSTIC_WIDE_COUNT) return ivec4(origin + ivec2(plane * side, 0), side, wideHeight);
    int width = EXTENDED_CAUSTIC_WIDE_COUNT * side / EXTENDED_CAUSTIC_NARROW_COUNT;
    return ivec4(origin + ivec2((plane - EXTENDED_CAUSTIC_WIDE_COUNT) * width, wideHeight), width, frontHeight);
}

vec2 extendedCausticCoord(vec3 point, int slot, int sideTile, int waterTile) {
    ExtendedCausticPlane plane = EXTENDED_CAUSTIC_PLANES[slot];
    ivec4 rect = extendedCausticRect(slot, sideTile, waterTile);
    vec2 f = clamp((extendedCausticUv(point, plane.axis) - plane.low) / (plane.high - plane.low), 0.0, 1.0);
    return vec2(rect.xy) + 1.0 + f * vec2(rect.zw - 2);
}

int repoCeramicAtlasCapacity(ivec2 extent) {
    return max(0, min(extent.x * 2 / 3, extent.y));
}

ivec3 repoCeramicAtlas(ivec2 size) {
    ivec2 usable = size - ivec2(0, ADAPT_ROWS);
    int waterTile = waterAtlasTile(size);
    int waterWidth = WATER_COLUMNS * waterTile;
    ivec2 gi = giAtlasOrigin(size);
    int giWidth = nativeGiWidth(giAtlasAvailable(size));
    int giHeight = giWidth >= 3 ? nativeGiHeight(giAtlasAvailable(size)) : 0;
    if (gi.y + giHeight > usable.y) {
        giWidth = 0;
        giHeight = 0;
    }
    int waterTop = waterAtlasEnd(size);

    ivec2 top = ivec2(0, max(waterTop, gi.y + giHeight));
    int capacity = repoCeramicAtlasCapacity(usable - top);
    ivec2 chosen = top;

    ivec2 side = ivec2(gi.x + max(giWidth, 64), 0);
    int candidate = repoCeramicAtlasCapacity(usable - side);
    if (candidate > capacity) { chosen = side; capacity = candidate; }

    ivec2 aboveGi = ivec2(gi.x, gi.y + giHeight);
    candidate = repoCeramicAtlasCapacity(usable - aboveGi);
    if (candidate > capacity) { chosen = aboveGi; capacity = candidate; }

    ivec2 aboveWater = ivec2(0, waterTop);
    candidate = repoCeramicAtlasCapacity(ivec2(waterWidth, usable.y) - aboveWater);
    if (candidate > capacity) { chosen = aboveWater; capacity = candidate; }

    ivec2 pocket = ivec2((WATER_SHEETS % WATER_COLUMNS) * waterTile,
        WATER_ATLAS_Y + waterTile * 2);
    candidate = repoCeramicAtlasCapacity(ivec2(waterWidth, usable.y) - pocket);
    if (candidate > capacity) { chosen = pocket; capacity = candidate; }

    int base = capacity >= 16 ? 1 << int(floor(log2(float(min(capacity, 256))) + 0.00001)) : 0;
    return ivec3(chosen, base);
}

ivec3 repoMosaicAtlas(ivec2 size, ivec3 ceramic) {
    ivec2 usable = size - ivec2(0, ADAPT_ROWS);
    int top = max(waterAtlasEnd(size),
        giAtlasOrigin(size).y + nativeGiHeight(giAtlasAvailable(size)));
    ivec2 choice = ivec2(0, top);
    int room = 0;
    if (ceramic.y + ceramic.z <= top) {
        room = repoCeramicAtlasCapacity(usable - choice);
    } else {
        ivec2 candidate = ivec2(ceramic.x + ceramic.z * 3 / 2, top);
        room = repoCeramicAtlasCapacity(usable - candidate);
        choice = candidate;

        candidate = ivec2(0, max(top, ceramic.y + ceramic.z));
        int above = repoCeramicAtlasCapacity(usable - candidate);
        if (above > room) {
            choice = candidate;
            room = above;
        }
        candidate = ivec2(0, top);
        int left = repoCeramicAtlasCapacity(ivec2(ceramic.x, usable.y) - candidate);
        if (left > room) {
            choice = candidate;
            room = left;
        }
    }
    int base = room >= 16 ? 1 << int(floor(log2(float(min(room, 256))) + 0.00001)) : 0;
    return ivec3(choice, base);
}

ivec2 repoCeramicMipOffset(int base, int level) {
    return level == 0 ? ivec2(0) : ivec2(base, base - ((base >> level) << 1));
}

vec4 repoCeramicF16(vec4 v) {
    return vec4(unpackHalf2x16(packHalf2x16(v.xy)), unpackHalf2x16(packHalf2x16(v.zw)));
}

vec4 repoCeramicBilinear(sampler2D atlas, ivec3 tile, vec2 uv, int level) {
    int width = tile.z >> level;
    ivec2 offset = tile.xy + repoCeramicMipOffset(tile.z, level);
    if (width == 1) return texelFetch(atlas, offset, 0);
    vec2 texel = fract(uv) * float(width);
    if (repoHardwareLinear && all(greaterThanEqual(texel, vec2(0.5))) &&
        all(lessThanEqual(texel, vec2(float(width) - 0.5)))) {
        return textureLod(atlas, (vec2(offset) + texel) / vec2(textureSize(atlas, 0)), 0.0);
    }
    vec2 addr = texel - 0.5;
    ivec2 base = ivec2(floor(addr));
    ivec2 mask = ivec2(width - 1);
    vec2 frac = fract(addr);
    vec4 a = texelFetch(atlas, offset + (base & mask), 0);
    vec4 b = texelFetch(atlas, offset + ((base + ivec2(1, 0)) & mask), 0);
    vec4 c = texelFetch(atlas, offset + ((base + ivec2(0, 1)) & mask), 0);
    vec4 d = texelFetch(atlas, offset + ((base + ivec2(1, 1)) & mask), 0);
    return mix(mix(a, b, frac.x), mix(c, d, frac.x), frac.y);
}

vec4 repoCeramicTrilinear(sampler2D atlas, ivec3 tile, vec2 uv, int low, float blend) {
    vec4 a = repoCeramicBilinear(atlas, tile, uv, low);
    if (blend <= 0.00001) return a;
    return mix(a, repoCeramicBilinear(atlas, tile, uv, low + 1), blend);
}

vec4 repoSampleCeramic(sampler2D atlas, vec2 uv, vec2 halfTile, bool mosaic) {
    ivec2 size = textureSize(atlas, 0);
    ivec4 metadata = ivec4(texelFetch(atlas, size - ivec2(mosaic ? 3 : 2, 1), 0));
    ivec3 tile = metadata.xyz;
    if (tile.z < 16) return vec4(0.0);
    float major = max(halfTile.x, halfTile.y) * 2.0;
    float minor = min(halfTile.x, halfTile.y) * 2.0;
    float samplingWidth = max(max(minor, major * 0.25), 1.0 / 256.0);
    float level = clamp(log2(samplingWidth * float(tile.z)), 0.0, float(metadata.w));
    int low = int(level);
    float blend = level - float(low);
    float ratio = major / samplingWidth;
    if (ratio <= 1.15 || (tile.z >> low) == 1) {
        return repoCeramicTrilinear(atlas, tile, uv, low, blend);
    }
    int taps = min(4, int(ceil(ratio)));
    float span = clamp(ratio - 1.0, 0.0, 1.0);
    vec2 axis = halfTile.x >= halfTile.y ? vec2(major * span, 0.0) : vec2(0.0, major * span);
    vec4 total = vec4(0.0);
    for (int i = 0; i < 4; ++i) {
        if (i >= taps) break;
        vec2 at = uv + axis * ((float(i) + 0.5) / float(taps) - 0.5);
        total += repoCeramicTrilinear(atlas, tile, at, low, blend);
    }
    return total / float(taps);
}

struct ViewPose {
    vec3 position;
    mat3 basis;
};

ViewPose loadView(sampler2D controls, int address) {
    ViewPose spawn = ViewPose(SPAWN_EYE, mat3(1.0));
    ivec2 size = textureSize(controls, 0);
    if (size.x < 8 || size.y < 1) return spawn;
    vec4 eye = texelFetch(controls, ivec2(address, 0), 0);
    vec4 angles = texelFetch(controls, ivec2(address + 1, 0), 0);
    if (eye.w < 0.5 || angles.w > 0.5) return spawn;
    vec2 s = sin(angles.xy);
    vec2 c = cos(angles.xy);
    vec3 forward = vec3(s.x * c.y, s.y, c.x * c.y);
    vec3 right = vec3(c.x, 0.0, -s.x);
    return ViewPose(eye.xyz, mat3(right, cross(forward, right), forward));
}

vec2 pixelJitter(int frame) {
    vec2 r2 = vec2(0.7548776662466927, 0.5698402909980532);
    return fract((float(frame & 4095) + 0.5) * r2) - 0.5;
}

float surfaceTag(Hit hit, vec3 p, bool wet) {
    if (hit.surface == SKY) return 2047.0;
    vec3 n = vec3(-hit.normal.x, hit.normal.yz);
    vec3 axis = abs(n);
    float face = dot(axis, vec3(0, 2, 4)) + float(n.x + n.y + n.z < 0.0);
    float tag = 1.0 + 129.0 * face + dot(axis, round(galleryWorld(p)));
    return hit.surface == WATER ? -1024.0 - tag : (wet ? -tag : tag);
}

vec2 projected(ViewPose view, vec3 anchor, vec2 resolution, float pixel) {
    vec3 v = transpose(view.basis) * (anchor - view.position);
    return v.z > 0.00001 ? v.xy / (v.z * pixel) + resolution * 0.5 : vec2(-1e8);
}


bool repoCheckerboardFits(ivec2 size) {
    return size.x >= 32 && size.y >= 32 && size.x * size.y >= 1500000;
}

bool repoCheckerboardActive(sampler2D screen, ivec2 size) {
    if (!repoCheckerboardFits(size)) return false;
    vec4 marker = texelFetch(screen, size - 1, 0);
    return marker.w == -1.0 && all(equal(marker.xy, vec2(size)));
}

int repoCheckerboardWidth(int width) {
    return (width + 1) / 2;
}

float repoCheckerboardScreenX(ivec2 raw, int width) {
    return min(float(raw.x * 2 + (raw.y & 1)) + 0.5, float(width) - 0.5);
}

const uint FRAME_TAG_MASK = 0x0fffu;
const uint WATER_TAG_END = 1024u;
const uint HISTORY_NEUTRAL = 0x08000000u;
const uint HISTORY_FORMAT = 0x40000000u;

uint frameTag(uint metadata) {
    return metadata & FRAME_TAG_MASK;
}

uint historyData(float packet) {
    uint word = floatBitsToUint(packet);
    return (word & 0xf0000000u) == HISTORY_FORMAT ? word & 0x0fffffffu : 0u;
}

vec4 encodeHistory(vec3 color, uint tag, bool neutral, uint shadow) {
    uint white = neutral ? HISTORY_NEUTRAL : 0u;
    return vec4(clamp(color, vec3(0.0), vec3(65504.0)),
        uintBitsToFloat(HISTORY_FORMAT | white | (shadow << 12u) | tag));
}

const int POOL_WALL_ID = 1;
const int POOL_WATER_ID = 9;
const int POOL_MOSAIC_ID = 3;
const int POOL_GLASS_CYAN = 14;
const int POOL_GLASS_MAGENTA = 15;
const int POOL_GLASS_YELLOW = 16;
const int POOL_GLASS_FIRST = POOL_GLASS_CYAN;
const int POOL_GLASS_END = POOL_GLASS_YELLOW + 1;
const int POOL_LIGHT_WHITE = 17;
const int POOL_LIGHT_RED = 18;
const int POOL_LIGHT_GREEN = 19;
const int POOL_LIGHT_BLUE = 20;
const int POOL_LIGHT_FIRST = POOL_LIGHT_WHITE;
const int POOL_LIGHT_END = POOL_LIGHT_BLUE + 1;
const int POOL_WINDOW_Z = 39;
const int POOL_BAY_SOUTH = 45;
const int POOL_BAY_NORTH = 53;
const int POOL_BAY_CENTER = (POOL_BAY_SOUTH + POOL_BAY_NORTH) / 2;
const int POOL_WATER_FIRST_Z = 34;
const int POOL_DEEP_FIRST_Z = 90;
const int POOL_WATER_END_Z = 94;
const float POOL_GLASS_IOR = 1.50000000;
const float POOL_GLASS_ROUGHNESS = 0.00000000;
const float POOL_MOSAIC_SCALE = 10.0000000;
const float POOL_MOSAIC_JOINT = 0.0426356606;
const float POOL_MOSAIC_ROUGHNESS = 0.159999996;
const float POOL_MOSAIC_VARIATION = 0.0250000004;
const float POOL_MOSAIC_BUMP = 0.00150000001;
const vec3 POOL_MOSAIC_BASE = vec3(0.179600000, 0.405000001, 0.560999990);
const vec3 POOL_MOSAIC_GROUT = vec3(0.660000026, 0.689999998, 0.680000007);

const vec3 POOL_MOSAIC_PALETTE[3] = vec3[3](
    vec3(0.419999987, 0.670000017, 0.750000000),
    vec3(0.100000001, 0.370000005, 0.560000002),
    vec3(0.0179999992, 0.0949999988, 0.280000001)
);

const int POOL_PANES[3] = int[3](POOL_GLASS_YELLOW, POOL_GLASS_CYAN, POOL_GLASS_MAGENTA);

const vec3 POOL_GLASS_ABSORPTION[3] = vec3[3](
    vec3(2.40000010, 0.0799999982, 0.0599999987),
    vec3(0.0799999982, 2.40000010, 0.140000001),
    vec3(0.0599999987, 0.119999997, 2.40000010)
);

const vec3 POOL_LIGHT_ALBEDO[4] = vec3[4](
    vec3(0.449999988, 0.441000015, 0.423000008),
    vec3(0.449999988, 0.0113000004, 0.00669999979),
    vec3(0.0113000004, 0.449999988, 0.0225000009),
    vec3(0.0157999992, 0.0405000001, 0.449999988)
);

const vec3 POOL_LIGHT_EMISSION[4] = vec3[4](
    vec3(0.203797981, 0.199722022, 0.191570103),
    vec3(0.863695860, 0.0215923954, 0.0129554374),
    vec3(0.00690488517, 0.276195407, 0.0138097703),
    vec3(0.0486080721, 0.124992184, 1.38880205)
);

const RepoCeramicGrid POOL_MOSAIC_FINE = RepoCeramicGrid(6, 0x4d617465u, 135.722229, 0.00385438977);
const RepoCeramicGrid POOL_MOSAIC_COARSE = RepoCeramicGrid(2, 0x476c617au, 177.250000, 0.00655737706);

int repoPoolLightCell(ivec3 cell) {
    if (cell.y != 9) return POOL_WALL_ID;
    switch (cell.x + 16 * cell.z) {
        case 5 + 16 * POOL_WINDOW_Z: return POOL_LIGHT_GREEN;
        case 8 + 16 * POOL_WINDOW_Z: return POOL_LIGHT_RED;
        case 6 + 16 * (POOL_BAY_CENTER - 1): return POOL_LIGHT_RED;
        case 5 + 16 * POOL_BAY_CENTER: return POOL_LIGHT_BLUE;
        case 7 + 16 * POOL_BAY_CENTER: return POOL_LIGHT_WHITE;
        case 6 + 16 * (POOL_BAY_CENTER + 1): return POOL_LIGHT_GREEN;
    }
    return POOL_WALL_ID;
}

bool repoPoolIsGlass(int id) {
    return id >= POOL_GLASS_FIRST && id < POOL_GLASS_END;
}

bool repoPoolIsLight(int id) {
    return id >= POOL_LIGHT_FIRST && id < POOL_LIGHT_END;
}

int repoPoolGlassCell(ivec3 cell) {
    if (cell.x != 11 || cell.y < 4 || cell.y > 6 || cell.z < POOL_WINDOW_Z || cell.z >= POOL_WINDOW_Z + 3) return 0;
    return POOL_PANES[cell.z - POOL_WINDOW_Z];
}

int repoPoolSolidId(ivec3 cell) {
    if (cell.z < POOL_WINDOW_Z || cell.z > POOL_BAY_NORTH) return POOL_WALL_ID;
    int glass = repoPoolGlassCell(cell);
    if (glass != 0) return glass;
    if (cell.z >= POOL_BAY_SOUTH && cell.y >= 2 && cell.y <= 4 && uint(cell.x) < 16u) {
        bool end = cell.z == POOL_BAY_SOUTH || cell.z == POOL_BAY_NORTH;
        uint row = cell.y == 2 ? (end ? 0x700u : 0x7f8u) : end ? (cell.y == 3 ? 0x8fcu : 0xffcu) : 0x804u;
        if (((row >> uint(cell.x)) & 1u) != 0u) return POOL_MOSAIC_ID;
    }
    return repoPoolLightCell(cell);
}

int repoPoolVoxelSurface(sampler2D atlas, ivec3 cell) {
    if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, ivec3(16, 16, 128)))) return SKY;
    uvec2 mask = columnMask(atlas, voxelAtlasOrigin(textureSize(atlas, 0)), cell.xy, cell.z >> 5);
    uint bit = voxelBit(cell.z);
    if ((mask.y & bit) != 0u) return WATER;
    return (mask.x & bit) != 0u ? SOLID : SKY;
}

vec3 repoPoolEmission(int id) {
    return repoPoolIsLight(id) ? POOL_LIGHT_EMISSION[id - POOL_LIGHT_FIRST] : vec3(0.0);
}

vec3 repoPoolAbsorption(int id) {
    if (repoPoolIsGlass(id)) return POOL_GLASS_ABSORPTION[id - POOL_GLASS_FIRST];
    return id == POOL_WATER_ID ? WATER_ABSORPTION : vec3(0.0);
}

vec4 repoMosaicDetail(vec2 uv, vec2 halfWidth) {
    vec3 fine = repoCeramicField(uv, POOL_MOSAIC_FINE);
    float coarse = repoCeramicField(uv, POOL_MOSAIC_COARSE).x;
    RepoBevel a = repoBevelProfile(uv.x, halfWidth.x, POOL_MOSAIC_JOINT);
    RepoBevel b = repoBevelProfile(uv.y, halfWidth.y, POOL_MOSAIC_JOINT);
    float dx = (fine.y * a.envelope + fine.x * a.derivative / float(POOL_MOSAIC_FINE.size)) * b.envelope;
    float dy = (fine.z * b.envelope + fine.x * b.derivative / float(POOL_MOSAIC_FINE.size)) * a.envelope;
    vec2 slope = vec2(a.mean * b.coverage, b.mean * a.coverage) - vec2(dx, dy) * POOL_MOSAIC_BUMP;
    float moment = a.moment * b.coverage + b.moment * a.coverage;
    moment += (dx * dx + dy * dy) * (POOL_MOSAIC_BUMP * POOL_MOSAIC_BUMP);
    return vec4(slope, coarse, moment);
}

vec3 repoMosaicTileRandom(vec2 q, vec2 h) {
    if (min(h.x, h.y) >= 0.5) return vec3(0.5);
    uvec3 seed = repoPcg3d(uvec3(uvec2(ivec2(floor(q))), 0x85ebca6bu));
    return vec3(repoU01(seed.x), repoU01(seed.y), repoU01(seed.z));
}

vec2 repoMosaicTileFlip(vec3 random) {
    return mix(vec2(1.0), vec2(-1.0), lessThan(random.yz, vec2(0.5)));
}

RepoMaterial repoMosaicMaterial(vec2 q, vec2 h, vec3 normal, vec3 random, vec4 detail) {
    float uvHalf = max(h.x, h.y);
    float gx = repoLineCoverage(q.x, h.x, POOL_MOSAIC_JOINT);
    float gy = repoLineCoverage(q.y, h.y, POOL_MOSAIC_JOINT);
    float grout = 1.0 - (1.0 - gx) * (1.0 - gy);
    float tileFade = (1.0 - smoothstep(0.35, 0.5, min(h.x, h.y))) / (1.0 + 48.0 * uvHalf * uvHalf);
    vec3 tileColor = POOL_MOSAIC_PALETTE[random.x < 0.3 ? 0 : random.x < 0.8 ? 1 : 2];
    vec3 color = mix(POOL_MOSAIC_BASE, tileColor, tileFade);
    color *= (1.0 + 0.016 * (random.z - 0.5) * tileFade) * (1.0 + 0.008 * detail.z);
    vec2 slope = detail.xy * repoMosaicTileFlip(random);
    float rough = POOL_MOSAIC_ROUGHNESS + detail.z * POOL_MOSAIC_VARIATION + 0.025 * (random.y - 0.5) * tileFade;
    float variance = 0.5 * max(0.0, detail.w - dot(slope, slope));
    float filteredRough = pow(max(rough * rough * rough * rough + variance, 1e-8), 0.25);
    return RepoMaterial(mix(color, POOL_MOSAIC_GROUT, grout), clamp(filteredRough, 0.045, 0.95),
        normalize(normal + repoSurfaceBasis(normal) * slope), 1.0 - grout);
}

RepoMaterial repoPoolSpecialMaterial(int id, vec3 normal) {
    if (repoPoolIsLight(id)) return RepoMaterial(POOL_LIGHT_ALBEDO[id - POOL_LIGHT_FIRST], 1.0, normal, 0.0);
    return RepoMaterial(vec3(0.0), POOL_GLASS_ROUGHNESS, normal, 1.0);
}

struct RepoPoolGlassSpan {
    float distance;
    vec3 outward;
    vec3 crossing;
    vec3 transmittance;
    int nextSurface;
};

RepoPoolGlassSpan repoTracePoolGlass(sampler2D atlas, Ray ray) {
    vec3 origin = galleryGrid(ray.origin);
    ivec3 cell = ivec3(floor(origin)) + VOXEL_GRID_OFFSET;
    int id = repoPoolGlassCell(cell);
    if (id == 0) {
        return RepoPoolGlassSpan(0.0, -ray.direction, -ray.direction, vec3(1.0), repoPoolVoxelSurface(atlas, cell));
    }
    vec3 inv = vec3(-ray.inv.x, ray.inv.yz);
    ivec3 step = 2 * ivec3(greaterThan(inv, vec3(0.0))) - 1;
    ivec3 farOffset = max(step, ivec3(0));
    float distance = 0.0;
    vec3 depth = vec3(0.0);
    for (int i = 0; i < 8; ++i) {
        vec3 edge = (vec3(cell + farOffset - VOXEL_GRID_OFFSET) - origin) * inv;
        edge = mix(edge, vec3(FAR), equal(ray.direction, vec3(0.0)));
        float nextDistance = min(edge.x, min(edge.y, edge.z));
        if (nextDistance >= FAR) break;
        ivec3 crossed = step * ivec3(lessThanEqual(edge, vec3(nextDistance + voxelTie(nextDistance))));
        depth += repoPoolAbsorption(id) * max(nextDistance - distance, 0.0);
        distance = nextDistance;
        cell += crossed;
        id = repoPoolGlassCell(cell);
        if (id == 0) {
            vec3 crossing = vec3(crossed) * vec3(-1.0, 1.0, 1.0);
            return RepoPoolGlassSpan(distance, voxelFace(crossing), crossing, exp(-depth), repoPoolVoxelSurface(atlas, cell));
        }
    }
    return RepoPoolGlassSpan(distance, -ray.direction, -ray.direction, exp(-depth), SKY);
}

Hit traceThroughGlass(sampler2D atlas, vec3 origin, vec3 direction, float reach, out vec3 throughput) {
    Ray ray = makeRay(origin, direction);
    throughput = vec3(1.0);
    float travelled = 0.0;
    for (int segment = 0; segment < 2; ++segment) {
        Hit hit = traceGallery(atlas, ray, false, reach - travelled);
        hit.t += travelled;
        if (hit.surface == SKY || segment > 0 || repoPoolGlassCell(hit.cell) == 0) return hit;
        vec3 entry = ray.origin + direction * (hit.t - travelled) - hit.normal * 0.00015;
        Ray inside = makeRay(clampedSurfacePoint(entry, hit.normal, vec3(hit.cell), false), direction);
        RepoPoolGlassSpan span = repoTracePoolGlass(atlas, inside);
        vec3 exit = inside.origin + direction * span.distance + span.crossing * 0.00015;
        travelled = hit.t + span.distance;
        throughput = span.transmittance * (1.0 - repoFresnel(abs(dot(direction, hit.normal)), 1.0, POOL_GLASS_IOR))
                   * (1.0 - repoFresnel(abs(dot(direction, span.outward)), 1.0, POOL_GLASS_IOR));
        if (span.nextSurface == SOLID) {
            return Hit(travelled, -span.outward, SOLID, galleryCell(exit));
        }
        if (travelled >= reach) return Hit(FAR, vec3(0.0), SKY, ivec3(0));
        ray = makeRay(exit, direction);
    }
    return Hit(FAR, vec3(0.0), SKY, ivec3(0));
}

vec3 sunTransmittance(sampler2D atlas, vec3 p, vec3 sun) {
    float facade = facadeShadow(p, sun, 0.0002, 0.0);
    if (facade >= 0.0) return vec3(1.0 - facade);
    ivec2 size = textureSize(atlas, 0);
    ivec2 offset = voxelAtlasOrigin(size);
    if (!voxelAtlasFits(size, offset)) return vec3(1.0);

    const ivec3 lower = ivec3(2, 0, 2) - VOXEL_GRID_OFFSET;
    const ivec3 upper = ivec3(12, 10, 95) - VOXEL_GRID_OFFSET;
    vec3 origin = galleryGrid(p);
    vec3 direction = vec3(-sun.x, sun.yz);
    bvec3 parallel = equal(direction, vec3(0.0));
    ivec3 front = ivec3(greaterThanEqual(direction, vec3(0.0)));
    ivec3 step = 2 * front - 1;
    vec3 inverse = vec3(step) / max(abs(direction), vec3(1e-20));
    vec3 a = (vec3(lower) - origin) * inverse;
    vec3 b = (vec3(upper) - origin) * inverse;
    vec3 entry = mix(min(a, b), vec3(-FAR), parallel);
    vec3 insideAxes = vec3(greaterThanEqual(origin, vec3(lower))) * vec3(lessThan(origin, vec3(upper)));
    vec3 exit = mix(max(a, b), FAR * insideAxes, parallel);
    float t = max(0.0, max(entry.x, max(entry.y, entry.z)));
    float end = min(23.0, min(exit.x, min(exit.y, exit.z)));
    if (t >= end) return vec3(1.0);

    float tie = voxelTie(t);
    ivec3 cell = ivec3(
        voxelSlice(t, tie, origin.x, direction.x, inverse.x),
        voxelSlice(t, tie, origin.y, direction.y, inverse.y),
        voxelSlice(t, tie, origin.z, direction.z, inverse.z));
    ivec3 crossed = step * ivec3(lessThanEqual(abs(entry - t), vec3(tie)));
    vec3 depth = vec3(0.0);
    float transmission = 1.0;
    bool insideGlass = false;
    for (int i = 0; i < 48; ++i) {
        bool inside = t < end && all(greaterThanEqual(cell, lower)) && all(lessThan(cell, upper));
        ivec3 world = cell + VOXEL_GRID_OFFSET;
        bool solid = inside && opaqueAt(atlas, offset, world);
        int pane = solid ? repoPoolGlassCell(world) : 0;
        bool glass = pane != 0;
        if (solid && !glass) return vec3(0.0);
        if (insideGlass != glass) {
            vec3 normal = voxelFace(vec3(crossed));
            float cosine = all(equal(normal, vec3(0.0))) ? max(abs(direction.x), max(abs(direction.y), abs(direction.z)))
                : abs(dot(direction, normal));
            transmission *= 1.0 - repoFresnel(cosine, 1.0, POOL_GLASS_IOR);
            insideGlass = glass;
        }
        if (!inside) break;

        vec3 edge = mix((vec3(cell + front) - origin) * inverse, vec3(FAR), parallel);
        float distance = min(edge.x, min(edge.y, edge.z));
        if (glass) depth += POOL_GLASS_ABSORPTION[pane - POOL_GLASS_FIRST] * max(min(end, distance) - t, 0.0);
        crossed = step * ivec3(lessThanEqual(edge, vec3(distance + voxelTie(distance))));
        cell += crossed;
        t = distance;
    }
    return transmission * exp(-depth);
}

bool repoPoolWindowReach(vec3 point) {
    if (point.x < -POOL_EDGE - 0.01) return false;
    float t0 = max(0.0, (-POOL_EDGE - point.x) / SUN_DIRECTION.x);
    float t1 = (FACADE_EDGE - point.x) / SUN_DIRECTION.x;
    vec2 near = point.yz + SUN_DIRECTION.yz * t0;
    vec2 far = point.yz + SUN_DIRECTION.yz * t1;
    float margin = 0.004 + SUN_RADIUS * t1;
    return near.x >= -margin && far.x <= 3.0 + margin &&
        near.y <= WINDOW_Z_MAX + margin && far.y >= WINDOW_Z_MIN - margin;
}

const vec4 ADAPT_COVER = vec4(-2.80782485, 0.82123756, 1.0, 0.86937404);
const vec3 ADAPT_WALL = vec3(0.8131861660, 0.8031202214, 0.7838825732);
const float ADAPT_LOG_MIN = -23.025850929940457;
const float ADAPT_LOG_MAX = 11.089866488461016;
const float ADAPT_BLACK_LOG = -18.420680743952367;
const float ADAPT_COVER_EV = -0.45;
const int ADAPT_BINS = 64;
const int ADAPT_STATE_X = 8;
const int ADAPT_DISPLAY_X = ADAPT_BINS;
const float LENS_STAMP_BIAS = 2.0;
const float LENS_WET_TIME = 0.12;
const float LENS_MAX_AGE = 4.0;
const float LENS_FILM_MIN = 1.15;
const float LENS_FILM_MAX = 2.2;
const float LENS_AGE_SCALE = 1024.0;
const uint LENS_PACKET_MARKER = 1u << 23u;

bool repoAdaptFits(ivec2 size) {
    return WATER_COLUMNS * waterAtlasTile(size) >= ADAPT_DISPLAY_X + 3 && size.y >= ADAPT_ROWS;
}

struct LensWetness {
    float age;
    float duration;
    uint seed;
};

bool repoLensActive(float packet) {
    return packet >= float(LENS_PACKET_MARKER) && packet < float(LENS_PACKET_MARKER << 1u);
}

float repoEncodeLens(float age, float duration, uint seed) {
    float timing = clamp((duration - LENS_FILM_MIN) / (LENS_FILM_MAX - LENS_FILM_MIN), 0.0, 1.0);
    uint timeCode = uint(age * LENS_AGE_SCALE);
    uint durationCode = uint(round(timing * 63.0));
    return float(LENS_PACKET_MARKER | timeCode | ((seed & 31u) << 12u) | (durationCode << 17u));
}

LensWetness repoDecodeLens(float packet) {
    uint code = uint(packet);
    float age = float(code & 4095u) / LENS_AGE_SCALE;
    float duration = mix(LENS_FILM_MIN, LENS_FILM_MAX, float((code >> 17u) & 63u) / 63.0);
    return LensWetness(age, duration, (code >> 12u) & 31u);
}

const mat3 ADAPT_TO_BRADFORD = mat3(
    vec3(0.4226580414, 0.0556908000, 0.0213792411),
    vec3(0.4913566407, 0.9615562081, 0.0876439216),
    vec3(0.0273644971, 0.0231893749, 0.9807434330)
);
const mat3 ADAPT_FROM_BRADFORD = mat3(
    vec3(2.5384479742, -0.1460003651, -0.0422883757),
    vec3(-1.2934825680, 1.1166224075, -0.0715900700),
    vec3(-0.0402432469, -0.0223285197, 1.0225073096)
);

float repoAdaptLuminance(vec3 color) {
    return dot(max(color, vec3(0.0)), vec3(0.2126, 0.7152, 0.0722));
}

vec3 repoAdaptNormalizeWhite(vec3 white) {
    float peak = max(max(white.x, white.y), max(white.z, 1e-12));
    return max(white / peak, vec3(0.2));
}

vec4 repoAdaptValidState(vec4 state) {
    bool valid = state.x >= ADAPT_LOG_MIN && state.x <= ADAPT_LOG_MAX &&
        all(greaterThanEqual(state.yzw, vec3(0.2))) && all(lessThanEqual(state.yzw, vec3(1.0001)));
    return valid ? state : ADAPT_COVER;
}

float repoAdaptPhotopic(float logLuminance) {
    return smoothstep(-11.512925464970229, -6.907755278982137, logLuminance);
}

float repoAdaptExposureGain(float logLuminance) {
    float ev = log2(0.1 / max(exp(logLuminance), 1e-10));
    return exp2(clamp(2.5 + ev * (ev < 0.0 ? 1.0 : 0.83), -20.0, 28.0) + ADAPT_COVER_EV);
}

mat3 repoAdaptDisplayMatrix(vec4 state) {
    vec3 white = state.yzw;
    float degree = mix(0.08, 0.2, repoAdaptPhotopic(state.x));
    vec3 destination = ADAPT_TO_BRADFORD * vec3(1.0);
    vec3 source = ADAPT_TO_BRADFORD * repoAdaptNormalizeWhite(white);
    vec3 gain = mix(vec3(1.0), destination / max(source, vec3(0.05)), degree);
    mat3 matrix = ADAPT_FROM_BRADFORD * mat3(
        ADAPT_TO_BRADFORD[0] * gain, ADAPT_TO_BRADFORD[1] * gain, ADAPT_TO_BRADFORD[2] * gain
    );
    float whiteScale = repoAdaptLuminance(white) / max(repoAdaptLuminance(matrix * white), 1e-12);
    return matrix * (whiteScale * repoAdaptExposureGain(state.x));
}

vec3 repoAdaptNight(vec3 color, float night) {
    if (night <= 0.0) return color;
    float luminance = repoAdaptLuminance(color);
    float response = 1.0 + luminance / 0.1;
    return mix(color, luminance * vec3(0.76, 0.86, 1.16), night / response)
        * pow(response, -0.83 * night);
}

struct RepoDisplayState {
    mat3 correction;
    float night;
    float lensPacket;
    float loading;
};

float repoLensPacket(sampler2D atlas, float time) {
    float stamp = texelFetch(atlas, ivec2(1, 0), 0).z;
    float age = time + LENS_STAMP_BIAS - stamp;
    if (!(stamp >= LENS_STAMP_BIAS && age >= 0.0 && age < LENS_MAX_AGE)) return 0.0;
    float duration = texelFetch(atlas, ivec2(6, 0), 0).z;
    uint seed = repoMix32(floatBitsToUint(stamp) ^ 0x6c656e73u);
    return repoEncodeLens(age, duration, seed);
}

RepoDisplayState repoDisplayState(sampler2D atlas, float time) {
    ivec2 size = textureSize(atlas, 0);
    if (!repoAdaptFits(size)) return RepoDisplayState(repoAdaptDisplayMatrix(ADAPT_COVER), 0.0, 0.0, 0.0);
    ivec2 origin = ivec2(ADAPT_DISPLAY_X, size.y - 1);
    vec4 c0 = texelFetch(atlas, origin, 0);
    vec4 c1 = texelFetch(atlas, origin + ivec2(1, 0), 0);
    vec4 c2 = texelFetch(atlas, origin + ivec2(2, 0), 0);
    const vec3 limit = vec3(exp2(29.0));
    if (!(c2.a >= 1.0 && c2.a <= 2.0 && c0.a >= 0.0 && c0.a <= 1.0) ||
        !all(lessThanEqual(abs(c0.xyz), limit)) || !all(lessThanEqual(abs(c1.xyz), limit)) ||
        !all(lessThanEqual(abs(c2.xyz), limit))) {
        return RepoDisplayState(repoAdaptDisplayMatrix(ADAPT_COVER), 0.0, 0.0, 1.0);
    }
    return RepoDisplayState(mat3(c0.xyz, c1.xyz, c2.xyz), c0.a, repoLensPacket(atlas, time), 2.0 - c2.a);
}

vec3 repoApplyAdapt(RepoDisplayState state, vec3 color) {
    return repoAdaptNight(max(state.correction * color, vec3(0.0)), state.night);
}

const int SHALLOW_GRID = 48;
const float SHALLOW_SPACING = 1.0 / float(SHALLOW_GRID);
const int SHALLOW_HALF_X = SHALLOW_GRID * 3 / 2;
const int SHALLOW_FIRST_Z = 12 * SHALLOW_GRID;
const int SHALLOW_LAST_Z = 38 * SHALLOW_GRID;
const int SHALLOW_COUNT = SHALLOW_HALF_X * (SHALLOW_LAST_Z - SHALLOW_FIRST_Z);

const int WINDOW_PHOTON_GRID = 24;
const float WINDOW_PHOTON_SPACING = 1.0 / float(WINDOW_PHOTON_GRID);
const int WINDOW_PHOTON_HALF_X = WINDOW_PHOTON_GRID * 3 / 2;
const int WINDOW_PHOTON_FIRST_Z = int(WINDOW_Z_MIN * float(WINDOW_PHOTON_GRID)) - 2;
const int WINDOW_PHOTON_LAST_Z = int(ceil(WINDOW_WATER_Z_MAX * float(WINDOW_PHOTON_GRID)));
const int WINDOW_PHOTON_COUNT = WINDOW_PHOTON_HALF_X * (WINDOW_PHOTON_LAST_Z - WINDOW_PHOTON_FIRST_Z);

int photonAtlasTop(ivec2 size, ivec3 ceramic, ivec3 mosaic) {
    int giTop = giAtlasOrigin(size).y + nativeGiHeight(giAtlasAvailable(size));
    int waterTop = waterAtlasEnd(size);
    return max(max(giTop, waterTop), max(ceramic.y + ceramic.z, mosaic.y + mosaic.z));
}

int shallowPhotonStart(ivec2 size, ivec3 ceramic, ivec3 mosaic) {
    int start = photonAtlasTop(size, ceramic, mosaic);
    int rows = (SHALLOW_COUNT + size.x - 1) / size.x;
    return start + rows <= size.y - ADAPT_ROWS ? start : -1;
}

int windowPhotonStart(ivec2 size, ivec3 ceramic, ivec3 mosaic, int shallowRow) {
    int water = waterAtlasTile(size);
    if (!extendedCausticFits(size, sideCausticTile(size, water), water)) return -1;
    int start = shallowRow >= 0 ? shallowRow + (SHALLOW_COUNT + size.x - 1) / size.x : photonAtlasTop(size, ceramic, mosaic);
    int rows = (WINDOW_PHOTON_COUNT + size.x - 1) / size.x;
    return start + rows <= size.y - ADAPT_ROWS ? start : -1;
}

const int CAUSTIC_SPAN_READY = 2;

ivec2 causticSpanOrigin(ivec2 size) {
    return ivec2(ADAPT_SAMPLES, size.y - ADAPT_ROWS);
}

ivec2 causticSpanAddress(int sheet, int row, int tile, ivec2 size) {
    ivec2 origin = causticSpanOrigin(size);
    int width = size.x - origin.x;
    int index = sheet * tile + row;
    return origin + ivec2(index % width, index / width);
}
