// SPDX-FileCopyrightText: 2026 HK-SHAO
// SPDX-License-Identifier: GPL-3.0-only

const uvec2 POOL_VOXEL_MASKS[25] = uvec2[](
    uvec2(0x0u, 0x0u), uvec2(0x7e000000u, 0x0u), uvec2(0x42000000u, 0x3c000000u),
    uvec2(0xfffffffeu, 0x0u), uvec2(0x7fffffffu, 0x0u), uvec2(0x43ffffffu, 0x3c000000u),
    uvec2(0xfffffffcu, 0x0u), uvec2(0xffe03ffeu, 0x1fc000u), uvec2(0xffe03fffu, 0x1fc000u),
    uvec2(0x2u, 0xfffffffcu), uvec2(0x40000000u, 0x3fffffffu), uvec2(0x4u, 0x0u),
    uvec2(0x202002u, 0x0u), uvec2(0x202003u, 0x0u), uvec2(0x202000u, 0x0u),
    uvec2(0x22202003u, 0x0u), uvec2(0x667ffffeu, 0x0u), uvec2(0x40000000u, 0x0u),
    uvec2(0x42222222u, 0x0u), uvec2(0x7fe66666u, 0x0u), uvec2(0x43e66666u, 0x0u),
    uvec2(0x22202002u, 0x0u), uvec2(0x7fc00000u, 0x0u), uvec2(0x7fe22222u, 0x0u),
    uvec2(0xfffdfffeu, 0x0u)
);

const uint POOL_VOXEL_INDEX[75] = uint[](
    0x0u, 0x0u, 0x0u, 0x0u, 0x0u, 0x0u,
    0x1010100u, 0x101u, 0x0u, 0x0u, 0x0u, 0x0u,
    0x0u, 0x1000000u, 0x1020202u, 0x0u, 0x0u, 0x3030000u,
    0x3030303u, 0x3030303u, 0x4040404u, 0x5050404u, 0x405u, 0x60606u,
    0x0u, 0x8080703u, 0x9090708u, 0x4040309u, 0x4040404u, 0x40a0a0au,
    0xb060000u, 0x6u, 0xc030000u, 0xc0f0e0du, 0x100c0c0cu, 0x11111104u,
    0x11111112u, 0x1311u, 0x60b06u, 0x0u, 0xe0d0c03u, 0xc0c0c0fu,
    0x1104100cu, 0x11121111u, 0x13111111u, 0x6060000u, 0x6u, 0xc030000u,
    0xc0f0d0du, 0x100c0c0cu, 0x11111104u, 0x11111112u, 0x1411u, 0x0u,
    0x0u, 0xc0c0c03u, 0xc0c0c15u, 0x1604100cu, 0x16171616u, 0x14161616u,
    0x0u, 0x0u, 0xc030000u, 0xc150c0cu, 0x100c0c0cu, 0x16161604u,
    0x16161617u, 0x1316u, 0x0u, 0x0u, 0x3030303u, 0x3030318u,
    0x4040303u, 0x4040404u, 0x4040404u
);

vec4 buildVoxelAtlas(ivec2 pixel) {
    int x = (pixel.x & 15) - 2;
    int word = pixel.x >> 4;
    if (x < 0 || x >= 10 || pixel.y >= 10 || word >= 3) return vec4(0.0);
    int i = x + 10 * word + 30 * pixel.y;
    uint code = (POOL_VOXEL_INDEX[i >> 2] >> uint(8 * (i & 3))) & 255u;
    uvec2 bits = POOL_VOXEL_MASKS[code];
    return vec4(bits.x & 65535u, bits.x >> 16u, bits.y & 65535u, bits.y >> 16u);
}

bool repoCeramicMipTexel(sampler2D previous, ivec2 pixel, ivec3 ceramic, int stage, bool mosaic, out vec4 color) {
    int base = ceramic.z;
    ivec2 local = pixel - ceramic.xy;
    if (base < 16 || any(lessThan(local, ivec2(0))) || local.y >= base || local.x >= base * 3 / 2) return false;
    int level = 0;
    int top = int(round(log2(float(base))));
    if (local.x >= base) {
        int remaining = base - 1 - local.y;
        if (remaining < 1) return false;
        level = top - int(floor(log2(float(remaining)) + 0.00001));
        local -= repoCeramicMipOffset(base, level);
        if (local.x >= (base >> level) || stage < level) return false;
    }

    if (stage > level) {
        color = texelFetch(previous, pixel, 0);
        if (stage == top + 1) color = repoCeramicF16(color);
        return true;
    }

    if (level > 0) {
        ivec2 parent = ceramic.xy + repoCeramicMipOffset(base, level - 1) + local * 2;
        color = 0.25 * (texelFetch(previous, parent, 0) +
            texelFetch(previous, parent + ivec2(1, 0), 0) +
            texelFetch(previous, parent + ivec2(0, 1), 0) +
            texelFetch(previous, parent + 1, 0));
        return true;
    }

    int batch = 256 / base;
    ivec2 start = local * batch;
    vec4 sum = vec4(0.0);
    for (int y = 0; y < batch; ++y) {
        for (int x = 0; x < batch; ++x) {
            vec2 q = (vec2(start + ivec2(x, y)) + 0.5) / 256.0;
            sum += mosaic ? repoMosaicDetail(q, vec2(0.5 / 256.0)) : repoCeramicDetail(q, vec2(0.5 / 256.0));
        }
    }
    color = sum / float(batch * batch);
    return true;
}

bool controlKey(int code) {
    return texelFetch(iChannel1, ivec2(code, 0), 0).r > 0.5;
}

const int CONTROL_KEYS[18] = int[](87, 38, 83, 40, 65, 37, 68, 39, 67, 81, 17, 16, 32, 69, 74, 76, 75, 73);

uint controlHeldKeys() {
    uint held = 0u;
    for (int i = 0; i < 18; ++i) held |= uint(controlKey(CONTROL_KEYS[i])) << uint(i);
    return held;
}

vec4 repoAdaptPackSample(uint bin, uint weight, uint moment, uvec4 chroma) {
    return vec4(
        float(bin | (weight << 6u) | (chroma.w << 15u)),
        float(moment | ((chroma.x & 2047u) << 13u)),
        float((chroma.x >> 11u) | ((chroma.y & 131071u) << 7u)),
        float((chroma.y >> 17u) | (chroma.z << 1u))
    );
}

vec4 repoAdaptSample(ivec2 cell) {
    vec2 uv = (vec2(cell) + 0.5) / float(ADAPT_SAMPLES);
    ivec2 size = textureSize(iChannel2, 0);
    if (repoCheckerboardActive(iChannel2, size)) size.x = repoCheckerboardWidth(size.x);
    vec2 q = uv * vec2(size) - 0.5;
    ivec2 p = ivec2(floor(q));
    vec2 f = fract(q);
    vec3 color = vec3(0.0);
    float coverage = 0.0;
    vec4 white = vec4(0.0);
    for (int y = 0; y < 2; ++y) {
        for (int x = 0; x < 2; ++x) {
            float area = (x == 0 ? 1.0 - f.x : f.x) * (y == 0 ? 1.0 - f.y : f.y);
            if (area == 0.0) continue;
            ivec2 pixel = clamp(p + ivec2(x, y), ivec2(0), size - 1);
            vec4 history = texelFetch(iChannel2, pixel, 0);
            vec3 radiance = history.rgb;
            uint metadata = historyData(history.w);
            if (metadata == 0u) continue;
            uint tag = frameTag(metadata);
            bool surface = tag >= WATER_TAG_END && tag != FRAME_TAG_MASK;
            color += radiance * area;
            coverage += (surface ? 1.0 : 0.15) * area;
            if ((metadata & HISTORY_NEUTRAL) != 0u && repoAdaptLuminance(radiance) > 1e-9
                && max(radiance.x, max(radiance.y, radiance.z)) < 64000.0) {
                vec3 incident = radiance / ADAPT_WALL;
                white += vec4(incident / (incident.x + incident.y + incident.z), 1.0) * area;
            }
        }
    }
    float value = clamp(log(max(repoAdaptLuminance(color), 1e-10)), ADAPT_LOG_MIN, ADAPT_LOG_MAX);
    vec2 d = uv - 0.5;
    float support = smoothstep(ADAPT_LOG_MIN, ADAPT_BLACK_LOG, value);
    float spatial = 256.0 * exp(-12.0 * dot(d, d)) * support;
    uint weight = uint(roundEven(spatial * coverage));
    if (weight == 0u) return vec4(0.0);
    float binValue = min((value - ADAPT_LOG_MIN) / (ADAPT_LOG_MAX - ADAPT_LOG_MIN)
        * float(ADAPT_BINS), float(ADAPT_BINS) - 0.0001);
    uint moment = uint(roundEven(fract(binValue) * 4096.0));
    uvec4 chroma = uvec4(roundEven(white * vec4(1023.0, 1023.0, 1023.0, 1.0) * spatial));
    return repoAdaptPackSample(uint(binValue), weight, moment, chroma);
}

float repoAdaptExposure(float previous, float desired, float dt, bool flying) {
    if (dt <= 0.0) return previous;
    float want = clamp(desired, ADAPT_LOG_MIN, ADAPT_LOG_MAX);
    float delta = want - previous;
    bool brighter = delta > 0.0;
    vec2 taus = flying ? vec2(0.15, 0.25) : vec2(0.25, 1.0);
    vec2 speeds = (flying ? vec2(6.0, 4.0) : vec2(3.0, 1.0)) * log(2.0);
    float tau = brighter ? taus.x : taus.y;
    float rate = brighter ? speeds.x : speeds.y;
    float distance = abs(delta);
    float transition = rate * tau;
    float linearTime = max(0.0, (distance - transition) / rate);
    float linear = min(dt, linearTime);
    float remaining = (distance - rate * linear) * exp(-(dt - linear) / tau);
    return clamp(want - sign(delta) * remaining, ADAPT_LOG_MIN, ADAPT_LOG_MAX);
}

vec4 repoAdaptState(vec4 previous, int row, float dt, bool flying, bool initialize) {
    vec2 bins[ADAPT_BINS];
    float total = 0.0;
    for (int pair = 0; pair < ADAPT_BINS / 2; ++pair) {
        vec4 partial = texelFetch(iChannel3, ivec2(pair, row), 0);
        bins[2 * pair] = partial.xy;
        bins[2 * pair + 1] = partial.zw;
        total += partial.x;
        total += partial.z;
    }
    float low = total * 0.1;
    float high = total * 0.9;
    float cursor = 0.0;
    float sum = 0.0;
    for (int bin = 0; bin < ADAPT_BINS; ++bin) {
        float count = bins[bin].x;
        if (count == 0.0) continue;
        float retained = max(0.0, min(cursor + count, high) - max(cursor, low));
        float fraction = bins[bin].y / (count * 4096.0);
        float value = mix(ADAPT_LOG_MIN, ADAPT_LOG_MAX, (float(bin) + fraction) / float(ADAPT_BINS));
        sum += retained * value;
        cursor += count;
    }
    float meter = total > 0.0 ? sum / max(high - low, 1e-6) : previous.x;
    uvec4 chromaSum = uvec4(0u);
    for (int column = ADAPT_BINS / 2; column < ADAPT_BINS; ++column) {
        chromaSum += uvec4(texelFetch(iChannel3, ivec2(column, row), 0));
    }
    vec4 chroma = vec4(chromaSum);
    vec3 wantWhite = repoAdaptNormalizeWhite(chroma.rgb);
    float confidence = smoothstep(0.01, 0.1, chroma.a / max(total, 1.0));
    if (initialize && total > 0.0) {
        return vec4(meter, repoAdaptNormalizeWhite(mix(vec3(1.0), wantWhite, confidence)));
    }
    float k = 1.0 - exp(-max(dt * confidence, 0.0) / 0.5);
    vec3 white = repoAdaptNormalizeWhite(exp(mix(log(repoAdaptNormalizeWhite(previous.yzw)), log(wantWhite), k)));
    return vec4(repoAdaptExposure(previous.x, meter, dt, flying), white);
}

bool repoAdaptTexel(ivec2 pixel, ivec2 size, int cachedFrames, float dt, bool flying, out vec4 result) {
    int last = size.y - 1;
    int sampleY = size.y - ADAPT_ROWS;
    bool meterFits = repoAdaptFits(size);
    if (meterFits && pixel.x < ADAPT_SAMPLES && pixel.y >= sampleY && pixel.y < last - 1) {
        result = cachedFrames >= 2 ? repoAdaptSample(ivec2(pixel.x, pixel.y - sampleY)) : vec4(0.0);
        return true;
    }
    if (pixel.y != last || pixel.x != ADAPT_STATE_X) return false;
    vec4 previous = cachedFrames >= 3 ? repoAdaptValidState(texelFetch(iChannel0, pixel, 0)) : ADAPT_COVER;
    result = meterFits && cachedFrames >= 3 ? repoAdaptState(previous, last, dt, flying, cachedFrames <= GI_SETTLED + 3) : ADAPT_COVER;
    return true;
}

vec3 causticRefractDifferential(vec3 i, vec3 di, vec3 n, vec3 dn) {
    const float eta = 1.0 / WATER_IOR;
    float c = dot(n, i);
    float k = 1.0 - eta * eta * (1.0 - c * c);
    if (k <= 1e-5) return vec3(0);
    float s = sqrt(k);
    float dc = dot(dn, i) + dot(n, di);
    float dmu = eta * dc + eta * eta * c * dc / s;
    return eta * di - dmu * n - (eta * c + s) * dn;
}

vec2 photonPlaneDifferential(vec3 ray, vec3 origin, vec3 direction, float distance) {
    vec3 p = origin + direction * distance;
    return p.xz - ray.xz * (p.y / ray.y);
}

vec3 solarFootprint(vec3 n, vec3 ray, float distance) {
    const float angle = SUN_RADIUS * 0.5;
    const float minVariance = 0.0085 * 0.0085 + (1.0 / 32.0) * (1.0 / 32.0) / 12.0;
    vec3 db = causticRefractDifferential(-SUN_DIRECTION, -SUN_BITANGENT, n, vec3(0));
    vec3 dt = causticRefractDifferential(-SUN_DIRECTION, -SUN_TANGENT, n, vec3(0));
    return vec3(minVariance, 0, minVariance) +
        causticCovariance(photonPlaneDifferential(ray, vec3(0), db, distance) * angle) +
        causticCovariance(photonPlaneDifferential(ray, vec3(0), dt, distance) * angle);
}

vec2 packPhotonFootprint(mat2 frame) {
    const vec2 invalid = vec2(-1.0, 0.0);
    float det = determinant(frame);
    if (!validPhotonArea(abs(det))) return invalid;
    mat2 inverseFrame = photonAdjugate(frame) / det;
    if (!all(lessThanEqual(abs(inverseFrame[0]), vec2(63.0))) ||
        !all(lessThanEqual(abs(inverseFrame[1]), vec2(63.0)))) return invalid;
    return vec2(uintBitsToFloat(packHalf2x16(inverseFrame[0] + 64.0)),
                uintBitsToFloat(packHalf2x16(inverseFrame[1] + 64.0)));
}

vec4 bakeShallowPhoton(vec2 source, RepoWaterField field) {
    vec3 raw = vec3(field.grad.x, 1.0, -field.grad.y);
    float invLength = inversesqrt(dot(raw, raw));
    vec3 n = raw * invLength;
    vec3 ray = refract(-SUN_DIRECTION, n, 1.0 / WATER_IOR);
    if (!(ray.y < -0.02)) return vec4(0.0, 0.0, -1.0, 0.0);
    float distance = -0.998 / ray.y;
    vec2 center = source + ray.xz * distance;
    vec3 nx = vec3(-field.curve.x, 0.0, field.curve.z);
    vec3 nz = vec3(field.curve.z, 0.0, -field.curve.y);
    nx = (nx - n * dot(n, nx)) * invLength;
    nz = (nz - n * dot(n, nz)) * invLength;
    vec3 dX = causticRefractDifferential(-SUN_DIRECTION, vec3(0), n, nx);
    vec3 dZ = causticRefractDifferential(-SUN_DIRECTION, vec3(0), n, nz);
    vec2 dx = photonPlaneDifferential(ray, vec3(1, 0, 0), dX, distance) * SHALLOW_SPACING;
    vec2 dz = photonPlaneDifferential(ray, vec3(0, 0, 1), dZ, distance) * SHALLOW_SPACING;
    vec3 covariance = solarFootprint(n, ray, distance);
    return vec4(center, packPhotonFootprint(photonFootprint(mat2(dx + dz, dz - dx), covariance)));
}

vec3 reflectedPhotonDerivative(vec3 n, vec3 derivative) {
    return 2.0 * (dot(SUN_DIRECTION, derivative) * n + dot(SUN_DIRECTION, n) * derivative);
}

vec2 windowPhotonPlane(vec3 derivative, vec3 ray, int axis) {
    vec3 projected = derivative - ray * (derivative[axis] / ray[axis]);
    return axis == 0 ? projected.yz : projected.xz;
}

vec4 bakeWindowReflection(vec2 source, RepoWaterField field, int tile, int side) {
    vec3 n = vec3(field.grad.x, 1.0, -field.grad.y);
    float invLength = inversesqrt(dot(n, n));
    n *= invLength;
    vec3 ray = reflect(-SUN_DIRECTION, n);
    if (!(ray.y > 0.02)) return vec4(0.0);
    vec3 origin = vec3(source.x, 0.002, source.y);
    Hit hit = traceGallery(iChannel0, makeRay(origin, ray), false, 12.0);
    if (hit.surface != SOLID || repoPoolSolidId(hit.cell) != POOL_WALL_ID) return vec4(0.0);
    vec3 point = origin + ray * hit.t;
    int slot = extendedCausticPlane(point, hit.normal);
    if (slot < 0 || slot > 1) return vec4(0.0);

    ExtendedCausticPlane plane = EXTENDED_CAUSTIC_PLANES[slot];
    vec3 nx = vec3(-field.curve.x, 0.0, field.curve.z);
    vec3 nz = vec3(field.curve.z, 0.0, -field.curve.y);
    vec3 rx = reflectedPhotonDerivative(n, (nx - n * dot(n, nx)) * invLength);
    vec3 rz = reflectedPhotonDerivative(n, (nz - n * dot(n, nz)) * invLength);
    vec2 dx = windowPhotonPlane(vec3(1, 0, 0) + rx * hit.t, ray, plane.axis) * WINDOW_PHOTON_SPACING;
    vec2 dz = windowPhotonPlane(vec3(0, 0, 1) + rz * hit.t, ray, plane.axis) * WINDOW_PHOTON_SPACING;
    float angle = SUN_RADIUS * 0.5 * hit.t;
    vec2 db = windowPhotonPlane(reflect(-SUN_BITANGENT, n) * angle, ray, plane.axis);
    vec2 dt = windowPhotonPlane(reflect(-SUN_TANGENT, n) * angle, ray, plane.axis);
    ivec4 rect = extendedCausticRect(slot, side, tile);
    vec2 texel = (plane.high.yx - plane.low.yx) / vec2(rect.wz - 2);
    vec2 variance = texel * texel / 12.0 + 0.0085 * 0.0085;
    vec3 covariance = vec3(variance.x, 0.0, variance.y) + causticCovariance(db) + causticCovariance(dt);
    float coordinate = slot == 0 ? point.y : -point.x;
    return vec4(coordinate, point.z, packPhotonFootprint(photonFootprint(mat2(dx + dz, dz - dx), covariance)));
}

const int GI_PREFIX_STEPS = 32;
const int GI_PREFIX_TEXELS = (NATIVE_GI_DIRECTORY_TEXELS + 4 * GI_PREFIX_STEPS - 1) / (4 * GI_PREFIX_STEPS);

ivec4 bakeGiCell(int row, int x) {
    if (row < 6 * NATIVE_GI_NEAR_ROWS) {
        int index = row % NATIVE_GI_NEAR_ROWS;
        return ivec4(x, index % 8 + 2, index / 8 + 53, row / NATIVE_GI_NEAR_ROWS);
    }
    row -= 6 * NATIVE_GI_NEAR_ROWS;
    int index = row % NATIVE_GI_FAR_ROWS;
    return ivec4(x, index < 510 ? index % 10 : (index - 510) % 2,
        index < 510 ? index / 10 + 2 : (index - 510) / 2 + 53, row / NATIVE_GI_FAR_ROWS);
}

ivec3 bakeGiNormal(int direction) {
    int axis = direction / 2;
    int s = 1 - 2 * (direction & 1);
    return ivec3(axis == 0, axis == 1, axis == 2) * s;
}

bool bakeGiSolid(ivec2 voxel, ivec3 cell) {
    return repoPoolGlassCell(cell) == 0 && opaqueAt(iChannel0, voxel, cell);
}

uint bakeGiRowMask(int row, ivec2 voxel) {
    ivec4 first = bakeGiCell(row, 2);
    ivec3 cell = first.xyz;
    ivec3 n = bakeGiNormal(first.w);
    uint mask = 0u;
    if (n.x != 0) {
        bool a = bakeGiSolid(voxel, cell + ivec3(min(n.x, 0), 0, 0));
        for (int x = 0; x < 10; ++x) {
            bool b = bakeGiSolid(voxel, cell + ivec3(x + max(n.x, 0), 0, 0));
            bool face = n.x > 0 ? a && !b : b && !a;
            mask |= uint(face) << uint(x);
            a = b;
        }
    } else {
        for (int x = 0; x < 10; ++x) {
            ivec3 point = cell + ivec3(x, 0, 0);
            bool face = bakeGiSolid(voxel, point) && !bakeGiSolid(voxel, point + n);
            mask |= uint(face) << uint(x);
        }
    }
    return mask;
}

ivec2 bakeGiAddress(ivec2 origin, int width, int index) {
    return origin + ivec2(index % width, index / width);
}

uvec4 bakeGiRead(ivec2 origin, int width, int index) {
    return uvec4(texelFetch(iChannel0, bakeGiAddress(origin, width, index), 0));
}

ivec4 bakeGiCounts(uvec4 words) {
    words -= (words >> 1u) & 0x55555555u;
    words = (words & 0x33333333u) + ((words >> 2u) & 0x33333333u);
    words = (words + (words >> 4u)) & 0x0f0f0f0fu;
    return ivec4((words * 0x01010101u) >> 24u);
}

int bakeGiTotal(ivec4 count) {
    return count.x + count.y + count.z + count.w;
}

int bakeGiPrefixBlock(ivec2 origin, int width, int group) {
    int start = group * GI_PREFIX_STEPS;
    int sum = 0;
    for (int i = 0; i < GI_PREFIX_STEPS && start + i < NATIVE_GI_DIRECTORY_TEXELS; ++i) {
        sum += bakeGiTotal(bakeGiCounts(bakeGiRead(origin, width, 1 + start + i)));
    }
    return sum;
}

vec4 bakeGiDirectory(ivec2 origin, int width, int record, int phase) {
    if (phase == 1) {
        ivec2 voxel = voxelAtlasOrigin(textureSize(iChannel0, 0));
        int row = 4 * record;
        uvec4 masks = uvec4(0u);
        for (int i = 0; i < 4; ++i) masks[i] = bakeGiRowMask(row + i, voxel);
        return vec4(masks);
    }
    uvec4 words = bakeGiRead(origin, width, 1 + record);
    if (phase != 3) return vec4(words);
    int group = record / GI_PREFIX_STEPS;
    int sum = 0;
    for (int i = 0; i < group / 4; ++i) {
        sum += bakeGiTotal(ivec4(bakeGiRead(origin, width, 1 + NATIVE_GI_DIRECTORY_TEXELS + i)));
    }
    ivec4 subtotal = ivec4(bakeGiRead(origin, width, 1 + NATIVE_GI_DIRECTORY_TEXELS + group / 4));
    for (int i = 0; i < (group & 3); ++i) sum += subtotal[i];
    for (int i = group * GI_PREFIX_STEPS; i < record; ++i) {
        sum += bakeGiTotal(bakeGiCounts(bakeGiRead(origin, width, 1 + i)));
    }
    ivec4 count = bakeGiCounts(words);
    ivec4 prefix = sum + ivec4(0, count.x, count.x + count.y, count.x + count.y + count.z);
    return vec4((uvec4(prefix) << 10u) | words);
}

int bakeGiFindFace(ivec2 origin, int width, int slot) {
    int minRow = 0;
    int maxRow = NATIVE_GI_ROWS;
    for (int i = 0; i < 13; ++i) {
        if (minRow == maxRow) break;
        int row = (minRow + maxRow) / 2;
        uint word = bakeGiRead(origin, width, 1 + row / 4)[row & 3];
        int limit = int(word >> 10u) + nativeGiBitCount(word & 1023u);
        if (limit <= slot) minRow = row + 1;
        else maxRow = row;
    }
    if (minRow == NATIVE_GI_ROWS) return -1;
    uint word = bakeGiRead(origin, width, 1 + minRow / 4)[minRow & 3];
    int lower = int(word >> 10u);
    if (slot < lower) return -1;
    uint bits = word & 1023u;
    for (int i = 0; i < slot - lower; ++i) bits &= bits - 1u;
    return 10 * minRow + firstOccupiedBit(bits, 1);
}

int bakeGiFaceId(ivec2 origin, int width, int slot) {
    int address = 1 + NATIVE_GI_DIRECTORY_TEXELS + slot / 4;
    uint entry = bakeGiRead(origin, width, address)[slot % 4];
    return int(entry >> 8u) - 1;
}

uint bakeGiOcclusion(ivec3 cell, ivec3 n, ivec3 u, ivec3 v) {
    ivec2 voxel = voxelAtlasOrigin(textureSize(iChannel0, 0));
    ivec3 p = cell + n;
    bool left = bakeGiSolid(voxel, p - u);
    bool right = bakeGiSolid(voxel, p + u);
    bool up = bakeGiSolid(voxel, p - v);
    bool down = bakeGiSolid(voxel, p + v);
    return uint(left) | (uint(right) << 1u) | (uint(up) << 2u) | (uint(down) << 3u) |
        (uint(!left && !up && bakeGiSolid(voxel, p - u - v)) << 4u) |
        (uint(!right && !up && bakeGiSolid(voxel, p + u - v)) << 5u) |
        (uint(!left && !down && bakeGiSolid(voxel, p - u + v)) << 6u) |
        (uint(!right && !down && bakeGiSolid(voxel, p + u + v)) << 7u);
}

// RGB9E5 irradiance from the converged 1920x1080 bake in a5f26d7.
#define GI_ENTRY(i, r, g, b, a) case i: return uvec4(r, g, b, a);

uvec4 giBakedIndex(int i) {
    switch (i / 32) {
        case 0:
            switch (i & 31) {
                GI_ENTRY(0,0x5402u,0x47d15u,0xdb4fau,0x17a36du) GI_ENTRY(1,0x20e8aau,0x28a7d3u,0x321b6du,0x3b4555u)
                GI_ENTRY(2,0x423e9fu,0x4ddb6du,0x582aa8u,0x5ef4fau) GI_ENTRY(3,0x69db69u,0x735546u,0x7aa7d1u,0x83db4fu)
                GI_ENTRY(4,0x8eaa36u,0x963e8au,0x9eda7du,0xa951b6u) GI_ENTRY(5,0xb1f455u,0xbad3e9u,0xc48db6u,0xcda2aau)
                GI_ENTRY(6,0xd49f4fu,0xdf6db6u,0xe94154u,0xee5415u) GI_ENTRY(7,0xf4db41u,0xfc3550u,0x1025355u,0x10a5535u)
                GI_ENTRY(8,0x1124003u,0x115aa80u,0x11a4022u,0x11db680u) GI_ENTRY(9,0x123546du,0x12b0115u,0x12fb402u,0x134a36du)
                GI_ENTRY(10,0x13d08aau,0x142a010u,0x1451b6du,0x14e4555u) GI_ENTRY(11,0x1550080u,0x156db6du,0x1612aa8u,0x1670402u)
                GI_ENTRY(12,0x169db68u,0x1725546u,0x1792011u,0x17cdb40u) GI_ENTRY(13,0x183aa36u,0x18b008au,0x18eda01u,0x19451b6u)
                GI_ENTRY(14,0x19c0455u,0x1a1d008u,0x1a58db6u,0x1aea82au) GI_ENTRY(15,0x1b42a82u,0x1b91b68u,0x1c0a0aau,0x1c6aa0au)
                GI_ENTRY(16,0x1cc0aa0u,0x1d00700u,0x1d31fe0u,0x1dbff80u) GI_ENTRY(17,0x1e4fc00u,0x1eae007u,0x1f0c00fu,0x1f6003fu)
                GI_ENTRY(18,0x1fc01ffu,0x2050ff8u,0x20e1fc0u,0x2157f80u) GI_ENTRY(19,0x21dfe00u,0x224f003u,0x22a801fu,0x230003fu)
                GI_ENTRY(20,0x23600ffu,0x23e07fcu,0x2473fe0u,0x2507f00u) GI_ENTRY(21,0x257fe00u,0x25ef801u,0x264c00fu,0x26a007fu)
                GI_ENTRY(22,0x27100feu,0x27803fcu,0x2801ff0u,0x289ff80u) GI_ENTRY(23,0x292fc00u,0x298f801u,0x29ee007u,0x2a4003fu)
                GI_ENTRY(24,0x2aa01ffu,0x2b303f8u,0x2ba0ff0u,0x2c27fc0u) GI_ENTRY(25,0x2cbfe00u,0x2d2f003u,0x2d8e007u,0x2de801fu)
                GI_ENTRY(26,0x2e4007fu,0x2eb01feu,0x2f303f8u,0x2fa03f0u) GI_ENTRY(27,0x30003f0u,0x30603f0u,0x30c03f0u,0x312c000u)
                GI_ENTRY(28,0x314ffffu,0x324ffffu,0x334ffffu,0x344ffffu) GI_ENTRY(29,0x354ffffu,0x364ffffu,0x374ffffu,0x384ffffu)
                GI_ENTRY(30,0x394ffffu,0x3a4ffffu,0x3b4ffffu,0x3c4ffffu) GI_ENTRY(31,0x3d4ffffu,0x3e4ffffu,0x3f4ffffu,0x404ffffu)
            }
            break;
        case 1:
            switch (i & 31) {
                GI_ENTRY(0,0x414ffffu,0x424ffffu,0x434ffffu,0x444ffffu) GI_ENTRY(1,0x454ffffu,0x464ffffu,0x474ffffu,0x484ffffu)
                GI_ENTRY(2,0x494ffffu,0x4a4ffffu,0x4b4ffffu,0x4c4ffffu) GI_ENTRY(3,0x4d4ffffu,0x4e4ffffu,0x4f4ffffu,0x504ffffu)
                GI_ENTRY(4,0x514ffffu,0x524ffffu,0x534ffffu,0x544ffffu) GI_ENTRY(5,0x554ffffu,0x564ffffu,0x574ffffu,0x584ffffu)
                GI_ENTRY(6,0x594ffffu,0x5a4ffffu,0x5b4ffffu,0x5c4ffffu) GI_ENTRY(7,0x5d4ffffu,0x5e4ffffu,0x5f4ffffu,0x604ffffu)
                GI_ENTRY(8,0x614ffffu,0x624ffffu,0x634ffffu,0x644ffffu) GI_ENTRY(9,0x654ffffu,0x6640000u,0x6640000u,0x6640000u)
                GI_ENTRY(10,0x6640000u,0x6640000u,0x664ffffu,0x674ffffu) GI_ENTRY(11,0x684ffffu,0x694ffffu,0x6a4ffffu,0x6b4ffffu)
                GI_ENTRY(12,0x6c4ffffu,0x6d4ffffu,0x6e4ffffu,0x6f4ffffu) GI_ENTRY(13,0x704ffffu,0x714ffffu,0x724ffffu,0x734ffffu)
                GI_ENTRY(14,0x744ffffu,0x754ffffu,0x764ffffu,0x774ffffu) GI_ENTRY(15,0x784ffffu,0x794ffffu,0x7a4ffffu,0x7b4ffffu)
                GI_ENTRY(16,0x7c4053fu,0x7cc8aaau,0x7d3a2aau,0x7daa8aau) GI_ENTRY(17,0x7e1aa2au,0x7e85e8au,0x7f0a2f4u,0x7f85517u)
                GI_ENTRY(18,0x8005545u,0x8075551u,0x80ea804u,0x812aa2au) GI_ENTRY(19,0x819aa8au,0x820aaa2u,0x8275552u,0x82e1554u)
                GI_ENTRY(20,0x8340555u,0x83ae249u,0x841ffffu,0x851ffffu) GI_ENTRY(21,0x861ffffu,0x871ffffu,0x881ffffu,0x891ffffu)
                GI_ENTRY(22,0x8a1ffffu,0x8b1ffffu,0x8c1ffffu,0x8d1ffffu) GI_ENTRY(23,0x8e1ffffu,0x8f1051fu,0x8f88aaau,0x8ffa2aau)
                GI_ENTRY(24,0x906a8aau,0x90daa2au,0x914508au,0x9192284u) GI_ENTRY(25,0x91d5514u,0x9235545u,0x92a5551u,0x931a804u)
                GI_ENTRY(26,0x935aa2au,0x93caa8au,0x943aaa2u,0x94a5552u) GI_ENTRY(27,0x9511554u,0x957f555u,0x961ffffu,0x971ffffu)
                GI_ENTRY(28,0x981ffffu,0x991ffffu,0x9a1ffffu,0x9b1ffffu) GI_ENTRY(29,0x9c1ffffu,0x9d1ffffu,0x9e100ffu,0x9e903fcu)
                GI_ENTRY(30,0x9f10ff0u,0x9f93fc0u,0xa01ff00u,0xa09fc00u) GI_ENTRY(31,0xa0ff003u,0xa15801fu,0xa1b00ffu,0xa2307fcu)
            }
            break;
        case 2:
            switch (i & 31) {
                GI_ENTRY(0,0xa2c1fe0u,0xa347f80u,0xa3cfe00u,0xa433801u) GI_ENTRY(1,0xa47ff00u,0xa4ffc00u,0xa55f003u,0xa5bc00fu)
                GI_ENTRY(2,0xa61803fu,0xa68007fu,0xa6f01feu,0xa7707f8u) GI_ENTRY(3,0xa7fffe0u,0xa8affffu,0xa9affffu,0xaaaffffu)
                GI_ENTRY(4,0xabaffffu,0xacaffffu,0xadaffffu,0xaeaffffu) GI_ENTRY(5,0xafaffffu,0xb0affffu,0xb1affffu,0xb2affffu)
                GI_ENTRY(6,0xb3affffu,0xb4affffu,0xb5affffu,0xb6affffu) GI_ENTRY(7,0xb7affffu,0xb8affffu,0xb9affffu,0xbaaffffu)
                GI_ENTRY(8,0xbbaffffu,0xbcaffffu,0xbdaffffu,0xbeaffffu) GI_ENTRY(9,0xbfaffffu,0xc0affffu,0xc1affffu,0xc2affffu)
                GI_ENTRY(10,0xc3affffu,0xc4affffu,0xc5a03ffu,0xc640000u) GI_ENTRY(11,0xc64ff00u,0xc6cffffu,0xc7cffffu,0xc8cffffu)
                GI_ENTRY(12,0xc9cffffu,0xcacffffu,0xcbc007fu,0xcc3e000u) GI_ENTRY(13,0xcc6ffffu,0xcd6ffffu,0xce6ffffu,0xcf6ffffu)
                GI_ENTRY(14,0xd06ffffu,0xd16ffffu,0xd26ffffu,0xd3603ffu)
            }
            break;
    }
    return uvec4(0);
}

uvec4 giBaked(int i) {
    switch (i / 32) {
        case 0:
            switch (i & 31) {
                GI_ENTRY(0,0x559a3a55u,0x5cfa9889u,0x5c42a119u,0x5ce72968u) GI_ENTRY(1,0x5d1b537fu,0x5d034777u,0x5cc72368u,0x640a4284u)
                GI_ENTRY(2,0x5cd3175du,0x5d57718au,0x5d678191u,0x5d53778au) GI_ENTRY(3,0x5d0b4b75u,0x66bbe502u,0x5da3a7b1u,0x5dc7bbb2u)
                GI_ENTRY(4,0x5d9fa3a1u,0x5d7b8f95u,0x5d336580u,0x65eb6ed9u) GI_ENTRY(5,0x639e5923u,0x65776f91u,0x5e03e5cau,0x641a82f1u)
                GI_ENTRY(6,0x5db7b5aau,0x63ca54e0u,0x5d8f9b9au,0x639a40dfu) GI_ENTRY(7,0x5d537789u,0x63722cdbu,0x642a5e82u,0x5de3d9c5u)
                GI_ENTRY(8,0x5e0fefc7u,0x5debd7b7u,0x5dcbc3aau,0x5d8b9b97u) GI_ENTRY(9,0x64c2ba9bu,0x5d97a9a9u,0x5e1ffdcdu,0x5e0ff1c0u)
                GI_ENTRY(10,0x5df7e1b6u,0x5da7b1a1u,0x6b9a1688u,0x5e13f9d8u) GI_ENTRY(11,0x63220aeeu,0x5e0ff1c2u,0x5dfbe3b7u,0x5db7bba4u)
                GI_ENTRY(12,0x663fa4e2u,0x63ce7d34u,0x65b79ba0u,0x633618f5u) GI_ENTRY(13,0x647ac106u,0x5e1ffdc9u,0x64228ef3u,0x5defddb5u)
                GI_ENTRY(14,0x63ea70eeu,0x5dbbbda6u,0x63ca62eeu,0x64668489u) GI_ENTRY(15,0x631e0af1u,0x633a1af4u,0x63260eeau,0x631a06e4u)
                GI_ENTRY(16,0x5de7dbb0u,0x64fadca2u,0x5dd3d3bcu,0x632e14f0u) GI_ENTRY(17,0x632e12ecu,0x63220ae5u,0x5dffedb9u,0x6baa2089u)
                GI_ENTRY(18,0x63220ef3u,0x634220f8u,0x632e12edu,0x631e08e5u) GI_ENTRY(19,0x5defe1b2u,0x665bb2e5u,0x63e68f3bu,0x65dfb5a8u)
                GI_ENTRY(20,0x635228fcu,0x6496d30bu,0x632a10ebu,0x643ea0f8u) GI_ENTRY(21,0x631e08e5u,0x640e88f5u,0x5dfbe9b5u,0x63e674f3u)
                GI_ENTRY(22,0x647a928cu,0x632e16f5u,0x634e26f8u,0x634220f2u) GI_ENTRY(23,0x632e14e9u,0x5e0ff7bcu,0x650ee8a5u,0x5df7edc5u)
                GI_ENTRY(24,0x634622f5u,0x63421ef1u,0x633216e9u,0x5e07f3bau) GI_ENTRY(25,0x6bae248au,0x632e16f6u,0x634e28fbu,0x633e1cf1u)
                GI_ENTRY(26,0x632e12e9u,0x5e17ffbfu,0x666bbce7u,0x63ea913bu) GI_ENTRY(27,0x65e7b9aau,0x63562cfdu,0x64a2db0du,0x633618efu)
                GI_ENTRY(28,0x644eaafcu,0x631e08e5u,0x641e92fau,0x5e03f1b9u) GI_ENTRY(29,0x63f680f7u,0x647a928bu,0x63321af6u,0x634e2afau)
                GI_ENTRY(30,0x634624f3u,0x633618ebu,0x630e00e0u,0x6516eca5u) GI_ENTRY(31,0x5dfbf1c7u,0x634222f6u,0x634622f2u,0x633216ebu)
            }
            break;
        case 1:
            switch (i & 31) {
                GI_ENTRY(0,0x631200e0u,0x6bb2268au,0x632e16f6u,0x634e28fau) GI_ENTRY(1,0x633618eeu,0x63260ee7u,0x5e03f3bcu,0x6663bae6u)
                GI_ENTRY(2,0x63de8b38u,0x65e3b5a9u,0x63522cfeu,0x64a2dd0du) GI_ENTRY(3,0x633214edu,0x6442a4f9u,0x631a06e4u,0x641e92f9u)
                GI_ENTRY(4,0x5de7dfb3u,0x63f67ef6u,0x6476908bu,0x632a16f5u) GI_ENTRY(5,0x634624f6u,0x633a1aefu,0x632a10e8u,0x5e03f1bau)
                GI_ENTRY(6,0x6502e2a3u,0x5de3e1c0u,0x633618f2u,0x633216eeu) GI_ENTRY(7,0x63220ce5u,0x5dfbedb8u,0x6baa2289u,0x631606f0u)
                GI_ENTRY(8,0x633a1af5u,0x632a10ecu,0x631202e2u,0x5e03efbau) GI_ENTRY(9,0x664baae3u,0x63ca7d33u,0x65cba9a6u,0x633618f4u)
                GI_ENTRY(10,0x6486cb09u,0x631a04e7u,0x64329af6u,0x5e17f9c1u) GI_ENTRY(11,0x63fe7ef2u,0x5dc7c9aau,0x63d66cefu,0x64628489u)
                GI_ENTRY(12,0x630e00ecu,0x63260eedu,0x63220ae9u,0x5e0ff5bdu) GI_ENTRY(13,0x5dc7cbaau,0x64e6d2a1u,0x5d9fb5afu,0x630e00e7u)
                GI_ENTRY(14,0x5e13f9c4u,0x5df3e3b2u,0x5dafbba2u,0x6b961688u) GI_ENTRY(15,0x5de3e1cdu,0x5e1bffd3u,0x5debdfbbu,0x5dcbcbadu)
                GI_ENTRY(16,0x5d8fa79bu,0x66178cddu,0x63a26328u,0x65978798u) GI_ENTRY(17,0x5e13fbd4u,0x644aa4fdu,0x5dcfcbb4u,0x63ea6ee6u)
                GI_ENTRY(18,0x5d9ba99cu,0x63c25ae6u,0x5d5f878du,0x639a46e1u) GI_ENTRY(19,0x6412567fu,0x5dabbdbbu,0x5dc7cbb9u,0x5dbfc3b0u)
                GI_ENTRY(20,0x5d8ba199u,0x5d477785u,0x648e9e95u,0x5d075185u) GI_ENTRY(21,0x5d7b97a2u,0x5d73939bu,0x5d577f8cu,0x5d034d75u)
                GI_ENTRY(22,0x66bfef02u,0x5d236396u,0x5d3b6f95u,0x5d135580u) GI_ENTRY(23,0x5cdb336cu,0x5c9b0b58u,0x65873ecdu,0x63321b08u)
                GI_ENTRY(24,0x651b3d7bu,0x5d13578bu,0x63b24adau,0x5cc7256du) GI_ENTRY(25,0x63661ec9u,0x5c8f0559u,0x635218cdu,0x5c3ed746u)
                GI_ENTRY(26,0x632e08c9u,0x5e6fb8cdu,0x5c9f116du,0x5ca31167u) GI_ENTRY(27,0x5c72f155u,0x5ceeda9au,0x5be69930u,0x5c26bf42u)
                GI_ENTRY(28,0x5c12b33cu,0x5c4a7e89u,0x5bb67926u,0x5bfaa339u) GI_ENTRY(29,0x5be29734u,0x5bc6307bu,0x5bb6792du,0x5c2ea305u)
                GI_ENTRY(30,0x5bfea742u,0x5c5eb4feu,0x5bf6a141u,0x5c66c108u) GI_ENTRY(31,0x54c69257u,0x5677aaccu,0x5bd68f3fu,0x5c32c75bu)
            }
            break;
        case 2:
            switch (i & 31) {
                GI_ENTRY(0,0x5c22bf58u,0x5ccf19b9u,0x54feac59u,0x560362c3u) GI_ENTRY(1,0x5c1abf5fu,0x5c970b86u,0x5c72f57bu,0x5c9ef1a0u)
                GI_ENTRY(2,0x54e29a56u,0x55d348c4u,0x5c6af37fu,0x5cdf3da5u) GI_ENTRY(3,0x5c9b118eu,0x5d274dd4u,0x54926e4du,0x557314b7u)
                GI_ENTRY(4,0x5c22c76au,0x5ca31793u,0x5c52e377u,0x639a574eu) GI_ENTRY(5,0x571f168eu,0x5e0b3ab2u,0x63e236b8u,0x642a8efcu)
                GI_ENTRY(6,0x6406890bu,0x63ce6d05u,0x63964cfau,0x64225082u) GI_ENTRY(7,0x64fed6a1u,0x6526f2a9u,0x5dcfd7e0u,0x65bb732du)
                GI_ENTRY(8,0x5d6793b5u,0x656f5b51u,0x5d075590u,0x64ef1949u) GI_ENTRY(9,0x5cc32977u,0x647ad533u,0x5c9b1169u,0x642aa51eu)
                GI_ENTRY(10,0x651ef0a8u,0x65c77d34u,0x659b795eu,0x651f3555u) GI_ENTRY(11,0x64a6f13fu,0x6452bf2au,0x657726b5u,0x65df62c3u)
                GI_ENTRY(12,0x65b74abcu,0x631a0f01u,0x665bd953u,0x5dd7e3ddu) GI_ENTRY(13,0x6613c57du,0x5d6f9fb4u,0x658b7d74u,0x5d2b7399u)
                GI_ENTRY(14,0x65072f58u,0x5d0b5f8eu,0x64b2fd44u,0x657324b4u) GI_ENTRY(15,0x6637c34fu,0x6603bd7au,0x658b7d74u,0x650f355au)
                GI_ENTRY(16,0x64bf0747u,0x65af46bcu,0x65ff74c4u,0x65db60c0u) GI_ENTRY(17,0x632a1b06u,0x6683f35du,0x5dffffe9u,0x6637dd85u)
                GI_ENTRY(18,0x5d9bbfc1u,0x65a38d78u,0x5d5f97a9u,0x652f4963u) GI_ENTRY(19,0x5d3b7f9cu,0x64cf0f49u,0x65a744bbu,0x665bdd58u)
                GI_ENTRY(20,0x6623d17fu,0x65ab937bu,0x65334d64u,0x64d7154cu) GI_ENTRY(21,0x65bf52bdu,0x660f80c8u,0x65d75ec1u,0x63322309u)
                GI_ENTRY(22,0x668ff95fu,0x630604f7u,0x664beb8au,0x5dabcbc7u) GI_ENTRY(23,0x65bf9f81u,0x5d6fa3adu,0x65334d64u,0x5d478ba0u)
                GI_ENTRY(24,0x64e72151u,0x65a742bau,0x665bdb56u,0x6633db84u) GI_ENTRY(25,0x65b79b7fu,0x65435769u,0x64eb2353u,0x65c756bfu)
                GI_ENTRY(26,0x66037ac6u,0x65e768c4u,0x63322109u,0x668ffb60u) GI_ENTRY(27,0x630202f6u,0x6643e589u,0x5da7c7c6u,0x65c3a182u)
                GI_ENTRY(28,0x5d6399aau,0x653f5568u,0x5d37819cu,0x64e31f50u) GI_ENTRY(29,0x659338b8u,0x6657d754u,0x661bcf7eu,0x659f8b78u)
                GI_ENTRY(30,0x65375168u,0x64e31f51u,0x65b34abbu,0x65fb74c6u) GI_ENTRY(31,0x65cb58bfu,0x631e1503u,0x6673e958u,0x5de3ede1u)
            }
            break;
        case 3:
            switch (i & 31) {
                GI_ENTRY(0,0x6633db86u,0x5d7fabbau,0x658b7f73u,0x5d377d9eu) GI_ENTRY(1,0x6513395du,0x5d176b93u,0x64d3134du,0x657326b4u)
                GI_ENTRY(2,0x662fc14eu,0x65f7b776u,0x658f8175u,0x6513395du) GI_ENTRY(3,0x64c70b4au,0x65973cbau,0x65c754beu,0x657f2eb6u)
                GI_ENTRY(4,0x5de3edeeu,0x662fc14du,0x5d83b1c7u,0x65d7a370u) GI_ENTRY(5,0x5d1f6d9fu,0x654f5b68u,0x5cd73f83u,0x64d71350u)
                GI_ENTRY(6,0x5cb32776u,0x646ad333u,0x6526faabu,0x65db8f3du) GI_ENTRY(7,0x65ab8766u,0x65233f5bu,0x64aef944u,0x645ecb30u)
                GI_ENTRY(8,0x65430ab0u,0x65470cb1u,0x64aeb69eu,0x5d2371b6u) GI_ENTRY(9,0x652f2719u,0x5cbb2d8du,0x64df0b33u,0x5c62f56au)
                GI_ENTRY(10,0x646acb29u,0x5c2ad154u,0x643ab324u,0x5bf2ad41u) GI_ENTRY(11,0x63ee850fu,0x63d63a82u,0x644ea0edu,0x64329f08u)
                GI_ENTRY(12,0x640a8b0au,0x5e1f92d4u,0x636a18c0u,0x638634dfu) GI_ENTRY(13,0x63722ce2u,0x5d12f6afu,0x5d977140u,0x5ddbab72u)
                GI_ENTRY(14,0x5ddfb782u,0x5c4a8095u,0x5b463d19u,0x5cc6f114u) GI_ENTRY(15,0x5b6e5727u,0x5d0b2b46u,0x5b725929u,0x5d133953u)
                GI_ENTRY(16,0x54e2a85du,0x5b920c7bu,0x5c3a9cffu,0x5caaf338u) GI_ENTRY(17,0x5532ce61u,0x568bbee5u,0x5c0e8300u,0x5c92e942u)
                GI_ENTRY(18,0x5502b05bu,0x563b8eddu,0x5bf67501u,0x5caaf955u) GI_ENTRY(19,0x54ba8a53u,0x55a738c3u,0x5bae4aeeu,0x5cef2974u)
                GI_ENTRY(20,0x56a2949fu,0x577b1ac2u,0x5716e2a6u,0x5cd69a97u) GI_ENTRY(21,0x5d42daacu,0x5d36d6a5u,0x5bf27505u,0x5c4ead1du)
                GI_ENTRY(22,0x5caae12fu,0x5d272748u,0x5d975f56u,0x63960c82u) GI_ENTRY(23,0x5ed7e8f6u,0x5eafd0e5u,0x5c7aeb4du,0x5ccf2164u)
                GI_ENTRY(24,0x5d3f6381u,0x5dcbb5a1u,0x634212e7u,0x5dcf9faeu) GI_ENTRY(25,0x662bab19u,0x640e5e98u,0x63ca3284u,0x5d4b7b9eu)
                GI_ENTRY(26,0x5d235f89u,0x5d7b95a3u,0x63aa6320u,0x6452c54cu) GI_ENTRY(27,0x636e2b0cu,0x65cb72ffu,0x643e80a0u,0x64065a8du)
                GI_ENTRY(28,0x63c27938u,0x5d678fa3u,0x5d0f598bu,0x6ba2512bu) GI_ENTRY(29,0x63f25292u,0x6426729bu,0x641e6a92u,0x5d83a5b1u)
                GI_ENTRY(30,0x5d6b91a0u,0x5d83a1a3u,0x5dffebbdu,0x6456c94cu) GI_ENTRY(31,0x64367a9du,0x64367c9eu,0x64327895u,0x5d175d86u)
            }
            break;
        case 4:
            switch (i & 31) {
                GI_ENTRY(0,0x5d678f9du,0x5dcfcfb8u,0x633a1af1u,0x63ba6714u) GI_ENTRY(1,0x5e57fdd9u,0x668be927u,0x648eb2adu,0x645e929au)
                GI_ENTRY(2,0x5da7bfbdu,0x5d8fabacu,0x5defe9cbu,0x63f29739u) GI_ENTRY(3,0x64a2fd67u,0x63ae551eu,0x660b9d08u,0x649abaaeu)
                GI_ENTRY(4,0x64729e9cu,0x63ea9745u,0x5dbbcbbdu,0x5d6797a7u) GI_ENTRY(5,0x6bca6d37u,0x64327a9bu,0x646a9ca5u,0x646e9e9du)
                GI_ENTRY(6,0x5dd7dfcau,0x5db7c7b8u,0x5dd3d7bbu,0x632a12eau) GI_ENTRY(7,0x64a2fd63u,0x646698a4u,0x6472a0a6u,0x646a9a9cu)
                GI_ENTRY(8,0x5d67959fu,0x5db3c7b4u,0x630a00e7u,0x635a30f9u) GI_ENTRY(9,0x63ee8b23u,0x634610f3u,0x6b5a0296u,0x64baccb3u)
                GI_ENTRY(10,0x647ea69eu,0x5debedd2u,0x5dcfd9bfu,0x631e0ef0u) GI_ENTRY(11,0x641eb546u,0x64d31d74u,0x63d66f2au,0x6637b90eu)
                GI_ENTRY(12,0x64bed0b3u,0x649ab6a1u,0x63fea34au,0x5defedcbu) GI_ENTRY(13,0x5d8bb3b1u,0x6bd6773au,0x644e8c9eu,0x648eb2aau)
                GI_ENTRY(14,0x6486aca1u,0x5df7f5d2u,0x5ddfe3c3u,0x5dfff5c7u) GI_ENTRY(15,0x633a1eefu,0x64af0564u,0x647aa4a6u,0x647eaaa8u)
                GI_ENTRY(16,0x6476a49fu,0x5d7fa7a6u,0x5dcbd7bau,0x631e0cecu) GI_ENTRY(17,0x636638fcu,0x64029928u,0x634e14f5u,0x6b5a0096u)
                GI_ENTRY(18,0x64c6d4b4u,0x648eb0a1u,0x5dfbf9d5u,0x5ddfe3c3u) GI_ENTRY(19,0x632614f2u,0x642ec149u,0x64df2576u,0x63e2792eu)
                GI_ENTRY(20,0x6633b70du,0x64c2d2b4u,0x649ab8a2u,0x6406ab4cu) GI_ENTRY(21,0x5e03fdd2u,0x5da3c1b8u,0x6bde7b3cu,0x64528e9fu)
                GI_ENTRY(22,0x648ab2aau,0x648eb2a1u,0x630200ecu,0x5de3e7c4u) GI_ENTRY(23,0x5dfff5c6u,0x633218ecu,0x64b30765u,0x647ea6a6u)
                GI_ENTRY(24,0x6482aca8u,0x6486aca0u,0x5d87aba8u,0x5dd3dbbcu) GI_ENTRY(25,0x631e0eedu,0x637a4502u,0x64069b29u,0x634a12f3u)
                GI_ENTRY(26,0x6b620697u,0x64cad6b4u,0x648aaea0u,0x5df3f3d3u) GI_ENTRY(27,0x5ddfe5c4u,0x632a16f3u,0x642abd48u,0x64df2576u)
                GI_ENTRY(28,0x63e2772cu,0x6633b50du,0x64c2d2b3u,0x6492b2a0u) GI_ENTRY(29,0x63fea349u,0x5dfbf7cfu,0x5d97bbb5u,0x6bda793bu)
                GI_ENTRY(30,0x6442849cu,0x6486aea9u,0x647ea89fu,0x5df3f5d2u) GI_ENTRY(31,0x5dcbd9beu,0x5debebc1u,0x63220ce7u,0x649ef95fu)
            }
            break;
        case 5:
            switch (i & 31) {
                GI_ENTRY(0,0x6472a2a6u,0x6472a4a7u,0x6472a09du,0x5d6b9ba0u) GI_ENTRY(1,0x5dbbcdb6u,0x630e04e8u,0x636234fbu,0x63f28d23u)
                GI_ENTRY(2,0x633e0af1u,0x6b560096u,0x64aec6b1u,0x6472a29du) GI_ENTRY(3,0x5dcfddc9u,0x5db3c7b6u,0x631a0cefu,0x6422b946u)
                GI_ENTRY(4,0x64c7176fu,0x63de752cu,0x6617a50au,0x64a6c2b0u) GI_ENTRY(5,0x647aa49du,0x63ea9945u,0x5dc7d5c1u,0x5d679ba7u)
                GI_ENTRY(6,0x6bce7139u,0x642e7a9au,0x64669ca5u,0x645a949au) GI_ENTRY(7,0x5db3cbc0u,0x5d97b5afu,0x5da7bdafu,0x5df3e7b9u)
                GI_ENTRY(8,0x648aed5bu,0x644e8ca0u,0x644e8ea1u,0x644a8a99u) GI_ENTRY(9,0x5d236b8cu,0x5d779fa3u,0x5ddbddbdu,0x634220f3u)
                GI_ENTRY(10,0x63d2791bu,0x5e4bf7d6u,0x6687eb28u,0x647eaaabu) GI_ENTRY(11,0x644a8a98u,0x5d8bafb6u,0x5d6795a1u,0x5ddfe5c7u)
                GI_ENTRY(12,0x6402a33du,0x64ab036au,0x63c26525u,0x65e38703u) GI_ENTRY(13,0x646a9ea8u,0x643e8296u,0x63be7b38u,0x5d6797a7u)
                GI_ENTRY(14,0x5d0b5f8eu,0x6bb66132u,0x63e64e90u,0x64126a99u) GI_ENTRY(15,0x641e7093u,0x5d4b85a4u,0x5d2b6f92u,0x5d2f718fu)
                GI_ENTRY(16,0x5d779999u,0x6446c34au,0x63fe5c96u,0x63fa5a96u) GI_ENTRY(17,0x63fa5a8fu,0x5c9f1569u,0x5ce3417bu,0x5d538799u)
                GI_ENTRY(18,0x5debe1bdu,0x63763d00u,0x5ddfb1b9u,0x6623ad18u) GI_ENTRY(19,0x640a649au,0x63da4688u,0x5cdb3b86u,0x5cb72573u)
                GI_ENTRY(20,0x5d3f7b9bu,0x63be792cu,0x6452cb50u,0x639a4919u) GI_ENTRY(21,0x65633cf0u,0x63d64891u,0x63961e7eu,0x635a3b1du)
                GI_ENTRY(22,0x5c8f0b6bu,0x5c3ad753u,0x6b7e3f22u,0x5e7bdaf1u) GI_ENTRY(23,0x5e9ff2f8u,0x5e77d4e4u,0x5c66f566u,0x5c2ecb4bu)
                GI_ENTRY(24,0x5c06af36u,0x5c0aa928u,0x639a5112u,0x5d230eb6u) GI_ENTRY(25,0x5daf64d3u,0x5d8b4ac5u,0x5ba27324u,0x5bc6892bu)
                GI_ENTRY(26,0x5bee9d2cu,0x5c2abd2eu,0x5d0f4769u,0x5c8eb6a2u) GI_ENTRY(27,0x5d0702bbu,0x5cdae4aeu,0x5b7a591cu,0x5b9e6d23u)
                GI_ENTRY(28,0x5bbe7f23u,0x5c02a523u,0x5c8af13fu,0x5c2e7e9au) GI_ENTRY(29,0x5c8ab8aeu,0x5c6aa4a3u,0x5b6a511du,0x5b966b2au)
                GI_ENTRY(30,0x5b7a5b23u,0x5c4ac72eu,0x5b7a5b29u,0x5baa7737u) GI_ENTRY(31,0x5bca8d41u,0x5c12b551u,0x5c52d348u,0x5d837dd9u)
            }
            break;
        case 6:
            switch (i & 31) {
                GI_ENTRY(0,0x5b9e753bu,0x5bd2954au,0x5c0ab557u,0x5c4ed962u) GI_ENTRY(1,0x5c7aed62u,0x5db799eau,0x5bb68346u,0x5c02b55eu)
                GI_ENTRY(2,0x5c72f97eu,0x5cc72991u,0x5cd72b8au,0x63360918u) GI_ENTRY(3,0x5b96713eu,0x5c3adb76u,0x5dabc7f6u,0x634e291eu)
                GI_ENTRY(4,0x5dd7cfe7u,0x641ea771u,0x0u,0x80000u) GI_ENTRY(5,0x19c4600u,0x1403600u,0x0u,0x0u)
                GI_ENTRY(6,0x0u,0x0u,0x0u,0x80200u) GI_ENTRY(7,0x55822441u,0x560a6e4bu,0x55923040u,0xa41c00u)
                GI_ENTRY(8,0x0u,0x0u,0x0u,0x0u) GI_ENTRY(9,0x0u,0x40000u,0x0u,0xa41c00u)
                GI_ENTRY(10,0x80200u,0x5ccf2b71u,0x5d436f8au,0x5dbbb79fu) GI_ENTRY(11,0x63360cdcu,0x63a24cf0u,0x63ea7700u,0x64028706u)
                GI_ENTRY(12,0x63f27d02u,0x781400u,0xa81e00u,0xa41c00u) GI_ENTRY(13,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(14,0x40000u,0x1483c00u,0x40000u,0x5d1f5b84u) GI_ENTRY(15,0x5d83979du,0x5ddfcbabu,0x634a16dfu,0x63da6afcu)
                GI_ENTRY(16,0x642a9d0fu,0x6432a110u,0x63ee7501u,0x5e4bf5b2u) GI_ENTRY(17,0x0u,0xb02000u,0x0u,0x0u)
                GI_ENTRY(18,0x0u,0x0u,0x0u,0x0u) GI_ENTRY(19,0x0u,0x0u,0x5d4f7992u,0x5dbbb9afu)
                GI_ENTRY(20,0x5dcbbda9u,0x5e23e7a0u,0x640a8906u,0x646abf1cu) GI_ENTRY(21,0x6476c91fu,0x6426970cu,0x635e22f6u,0x1b45400u)
                GI_ENTRY(22,0x0u,0x1b85600u,0x0u,0x0u) GI_ENTRY(23,0x0u,0x40000u,0x40000u,0x1544200u)
                GI_ENTRY(24,0x0u,0x5d879da4u,0x5dc7c3b4u,0x5d7b97a4u) GI_ENTRY(25,0x643aa30au,0x64aae92au,0x64bef52fu,0x649adf22u)
                GI_ENTRY(26,0x1b85400u,0x1b85600u,0x0u,0x1b85800u) GI_ENTRY(27,0x1303c00u,0x0u,0x1c05c00u,0x0u)
                GI_ENTRY(28,0xb02400u,0x841a00u,0x5da3b1abu,0x5dfbe5c2u) GI_ENTRY(29,0x633a16ebu,0x63ba60fcu,0x6466c11au,0x64db0736u)
                GI_ENTRY(30,0x64f3153bu,0x64cafd2fu,0x0u,0xb02400u) GI_ENTRY(31,0x0u,0xb42600u,0xb02400u,0x0u)
            }
            break;
        case 7:
            switch (i & 31) {
                GI_ENTRY(0,0x1784c00u,0x0u,0x1784c00u,0x1c86200u) GI_ENTRY(1,0x5dd3d3bbu,0x63220cecu,0x636630f4u,0x63e27705u)
                GI_ENTRY(2,0x648adb26u,0x64fb1b3eu,0x65072140u,0x64a6e527u) GI_ENTRY(3,0x639240f5u,0x40000u,0x80000u,0xb42600u)
                GI_ENTRY(4,0x0u,0x1805000u,0x0u,0x17c4e00u) GI_ENTRY(5,0x40000u,0x1cc6600u,0x0u,0x5df3e7c3u)
                GI_ENTRY(6,0x633616f0u,0x635a2af5u,0x639a4cf3u,0x64a2e728u) GI_ENTRY(7,0x65233348u,0x652b3747u,0x64cefd31u,0x63e67715u)
                GI_ENTRY(8,0x1845400u,0x1805200u,0x2848c00u,0x0u) GI_ENTRY(9,0x0u,0x1845400u,0x0u,0x0u)
                GI_ENTRY(10,0x0u,0x40000u,0x5e03f1c8u,0x632a10efu) GI_ENTRY(11,0x5e13ffd3u,0x64c2fb2bu,0x65333f4cu,0x655f5955u)
                GI_ENTRY(12,0x652b3944u,0x0u,0x40000u,0x1845400u) GI_ENTRY(13,0x0u,0x2147800u,0xc82e00u,0xbc2c00u)
                GI_ENTRY(14,0x1d87000u,0x0u,0x80200u,0x5e0ffbccu) GI_ENTRY(15,0x633618f2u,0x636636fau,0x63ea7f07u,0x64befb2fu)
                GI_ENTRY(16,0x6543494fu,0x655b5952u,0x65575753u,0x0u) GI_ENTRY(17,0x0u,0x0u,0x1ec7400u,0x1905c00u)
                GI_ENTRY(18,0x1e47800u,0x1e87800u,0x37cd800u,0x0u) GI_ENTRY(19,0x0u,0x631204e9u,0x63522af9u,0x638e4f02u)
                GI_ENTRY(20,0x6412970fu,0x64d70b37u,0x65575756u,0x655f5954u) GI_ENTRY(21,0x650f2741u,0x63b656feu,0x40000u,0x378d800u)
                GI_ENTRY(22,0x40000u,0x0u,0x0u,0x1986200u) GI_ENTRY(23,0x1f88400u,0x0u,0xc43200u,0xc0200u)
                GI_ENTRY(24,0x631e0cecu,0x636234feu,0x637e44feu,0x63da7501u) GI_ENTRY(25,0x64e7133au,0x65535554u,0x65635b53u,0x650b233eu)
                GI_ENTRY(26,0x640e9320u,0x19c6600u,0x1886400u,0x1f47e00u) GI_ENTRY(27,0x1886800u,0x1886800u,0xc0200u,0x2308c00u)
                GI_ENTRY(28,0x2048c00u,0x0u,0x2b8b600u,0x631608ebu) GI_ENTRY(29,0x63522cfau,0x632612f3u,0x64e71332u,0x65676156u)
                GI_ENTRY(30,0x6587735bu,0x65635f51u,0x0u,0x1a86c00u) GI_ENTRY(31,0x2549e00u,0xc83600u,0x2008a00u,0xc0200u)
            }
            break;
        case 8:
            switch (i & 31) {
                GI_ENTRY(0,0x2389400u,0x3a90200u,0x1fc8c00u,0x23c9400u) GI_ENTRY(1,0x63220eedu,0x63522efau,0x637e4701u,0x63ee8308u)
                GI_ENTRY(2,0x64ef1738u,0x655f5d55u,0x65937b5fu,0x65736957u) GI_ENTRY(3,0x1f88a00u,0x2008c00u,0x1a87000u,0x4412c00u)
                GI_ENTRY(4,0x1ac7400u,0xcc3a00u,0x4694600u,0x40000u) GI_ENTRY(5,0x2dcd000u,0x3b50800u,0x631e0eedu,0x635a32fcu)
                GI_ENTRY(6,0x639e5905u,0x642aa714u,0x64e7173au,0x6573675au) GI_ENTRY(7,0x65776958u,0x651f3343u,0x63c25f00u,0xcc3a00u)
                GI_ENTRY(8,0x3b90a00u,0x250a400u,0x2089600u,0x3c11600u) GI_ENTRY(9,0x1b88000u,0x218a200u,0x2e0da00u,0x214a200u)
                GI_ENTRY(10,0x21ca000u,0x632e16efu,0x63663afeu,0x63925303u) GI_ENTRY(11,0x63ea7f04u,0x64f31d3cu,0x65676157u,0x65776957u)
                GI_ENTRY(12,0x651b3143u,0x64229f25u,0x80000u,0x1b87c00u) GI_ENTRY(13,0x2e8dc00u,0x5e1c400u,0x48d6200u,0x3c52600u)
                GI_ENTRY(14,0x3cd2e00u,0xd84000u,0xc0200u,0x0u) GI_ENTRY(15,0x632a16f0u,0x635630fbu,0x632e18f4u,0x64f31934u)
                GI_ENTRY(16,0x65776b5au,0x657f6f58u,0x656b6354u,0x1706e00u) GI_ENTRY(17,0x1bc8200u,0x4a56600u,0x0u,0xdc4600u)
                GI_ENTRY(18,0x3e53800u,0x4455e00u,0x5f1e601u,0x1b48c00u) GI_ENTRY(19,0x42d4600u,0x632210edu,0x63522efbu,0x63864d04u)
                GI_ENTRY(20,0x63f68909u,0x64e71537u,0x656b6357u,0x65977d5fu) GI_ENTRY(21,0x657b715bu,0x72a3a01u,0x4395200u,0x521a401u)
                GI_ENTRY(22,0x80200u,0x531b401u,0x80200u,0x60e0201u) GI_ENTRY(23,0x6aa2801u,0x26cc600u,0x2bce000u,0x632a16f0u)
                GI_ENTRY(24,0x635e36fdu,0x63a25d07u,0x641ea111u,0x64f31d3bu) GI_ENTRY(25,0x656b6559u,0x6587735cu,0x650f2940u,0x63b658fdu)
                GI_ENTRY(26,0x48d7001u,0x3090001u,0xf44e00u,0x61a0e01u) GI_ENTRY(27,0x3f95801u,0x1808000u,0xd21c401u,0x4698a01u)
                GI_ENTRY(28,0x2b0e001u,0x3c14e01u,0x632612f0u,0x635e36feu) GI_ENTRY(29,0x638a4d03u,0x63ee8304u,0x64eb1736u,0x656b6356u)
                GI_ENTRY(30,0x65776957u,0x651b3143u,0x64229d23u,0x1cc9400u) GI_ENTRY(31,0xe44c00u,0x555d601u,0x4b9a201u,0x4799c01u)
            }
            break;
        case 9:
            switch (i & 31) {
                GI_ENTRY(0,0x63a3602u,0x79ebe03u,0x60a2a02u,0xeb26402u) GI_ENTRY(1,0x73e9803u,0x631a0aebu,0x634e2af8u,0x632212f2u)
                GI_ENTRY(2,0x64f31b33u,0x65736758u,0x6583715cu,0x65676151u) GI_ENTRY(3,0x200600u,0x555e002u,0x5a5f002u,0x48da802u)
                GI_ENTRY(4,0x50dd602u,0x3353202u,0x60a2803u,0xcd5cc03u) GI_ENTRY(5,0x6826c03u,0x4c5c602u,0x631608eau,0x634224f6u)
                GI_ENTRY(6,0x637640feu,0x63d67702u,0x64db0f35u,0x656f6759u) GI_ENTRY(7,0x65937b60u,0x657f715cu,0x4117201u,0x25cdc01u)
                GI_ENTRY(8,0x7bad803u,0x63a5004u,0x66a7204u,0xd8e1403u) GI_ENTRY(9,0x6e6a805u,0xd521004u,0xd6e1604u,0xd360804u)
                GI_ENTRY(10,0x631a0aebu,0x63522ef9u,0x63965504u,0x6416990fu) GI_ENTRY(11,0x64db0f36u,0x656f675au,0x65635f54u,0x650f2940u)
                GI_ENTRY(12,0x63aa4efbu,0x4358202u,0x67e6c03u,0x6ae8e05u) GI_ENTRY(13,0x4e1e604u,0x732cc07u,0x7830007u,0xce1e805u)
                GI_ENTRY(14,0xec6b207u,0xd321405u,0xcfe0005u,0x631e0aebu) GI_ENTRY(15,0x634a28f9u,0x637a42fdu,0x63e27d01u,0x64db0f36u)
                GI_ENTRY(16,0x654b4f4fu,0x656f6557u,0x650b2541u,0x641a9922u) GI_ENTRY(17,0x5620003u,0x722be06u,0xc71c604u,0xef6be07u)
                GI_ENTRY(18,0xe3a8607u,0xe629208u,0x1415b206u,0xf5f080au) GI_ENTRY(19,0xffb440bu,0x1445c406u,0x5e0ffdccu,0x633a1cf4u)
                GI_ENTRY(20,0x631206edu,0x64d3052du,0x654b4f4fu,0x656b6357u) GI_ENTRY(21,0x654f534eu,0xc79b603u,0x6527e07u,0x144dc205u)
                GI_ENTRY(22,0xf83200bu,0x1439c607u,0x1485ec08u,0x14a9fc09u) GI_ENTRY(23,0x1479f009u,0x14d6100au,0x14f21a0au,0x5df3edc6u)
                GI_ENTRY(24,0x632e14f1u,0x63522af5u,0x63a656f7u,0x64aef32bu) GI_ENTRY(25,0x65474d4fu,0x65676157u,0x655b5b53u,0x7bf280au)
                GI_ENTRY(26,0xcfe0e07u,0x14de0c08u,0x14b1fc09u,0x14f6260bu) GI_ENTRY(27,0x1602a20fu,0x16e71014u,0x167ae413u,0x1622bc12u)
                GI_ENTRY(28,0x17fb8817u,0x5de3e1c1u,0x633216f1u,0x63763efbu) GI_ENTRY(29,0x63f68709u,0x64aef52eu,0x652f414cu,0x653b474du)
                GI_ENTRY(30,0x64db0936u,0x638638f2u,0xc79cc06u,0xdbe6e0du) GI_ENTRY(31,0x14c6140cu,0x16cafc12u,0x1696f216u,0x17df9e1du)
            }
            break;
        case 10:
            switch (i & 31) {
                GI_ENTRY(0,0x1c7a1012u,0x1c6a0812u,0x1d3a6e16u,0x1c8a1812u) GI_ENTRY(1,0x5dcfd5bcu,0x631a08ebu,0x635228f4u,0x63c66afcu)
                GI_ENTRY(2,0x648edf22u,0x650f2b44u,0x651b3146u,0x64baf52du) GI_ENTRY(3,0x640a8f1fu,0xd523a0bu,0x1481f20au,0x14fa3a10u)
                GI_ENTRY(4,0x166ef019u,0x1cd64416u,0x1d82981cu,0x1dcec41fu) GI_ENTRY(5,0x1ebb3a27u,0x1e9b2a26u,0x1ef75e29u,0x5d97b1acu)
                GI_ENTRY(6,0x5df3e9c6u,0x5dabbfbbu,0x647ad119u,0x64f71d3du) GI_ENTRY(7,0x65132d43u,0x64df0d34u,0x1409b80au,0x1415cc0du)
                GI_ENTRY(8,0x15968815u,0x1c21ee16u,0x1d729c21u,0x243e141eu) GI_ENTRY(9,0x24924424u,0x24a65025u,0x24f2782au,0x24b25827u)
                GI_ENTRY(10,0x5d6b939du,0x5dc7cbb3u,0x5e0bf3c0u,0x634e20e2u) GI_ENTRY(11,0x645abd17u,0x64d30736u,0x64f71b3cu,0x64db0d36u)
                GI_ENTRY(12,0x154e5811u,0x15466215u,0x1cfe5619u,0x1d3a8625u) GI_ENTRY(13,0x1fd7de40u,0x2546ac34u,0x26574046u,0x2747c054u)
                GI_ENTRY(14,0x2c362e31u,0x2be6062du,0x5d337191u,0x5dafbdaeu) GI_ENTRY(15,0x631e06e3u,0x639248f0u,0x6436a911u,0x64a6eb2cu)
                GI_ENTRY(16,0x64b6f52cu,0x6466c31au,0x5e47fbb6u,0x14ce2812u) GI_ENTRY(17,0x15ae9a1fu,0x1c5e1820u,0x240e0425u,0x25baea3fu)
                GI_ENTRY(18,0x2bf20e36u,0x2d8ef052u,0x2e8b806bu,0x2e275067u) GI_ENTRY(19,0x2e335665u,0x5cdf3b78u,0x5d5f8998u,0x5defddb1u)
                GI_ENTRY(20,0x637e3cecu,0x641a990bu,0x647ad120u,0x647acd1du) GI_ENTRY(21,0x6436a712u,0x63ca6910u,0x14f63e18u,0x151a5623u)
                GI_ENTRY(22,0x1dcad836u,0x24663c37u,0x26cf9269u,0x2e3f5a74u) GI_ENTRY(23,0x34927e61u,0x3593167eu,0x369bb29bu,0x35a72a82u)
                GI_ENTRY(24,0x5c870564u,0x5cc32d76u,0x5c87096bu,0x63e676f7u) GI_ENTRY(25,0x645abf19u,0x6456bd17u,0x6432a90eu,0xf37362du)
                GI_ENTRY(26,0x1c01da1bu,0x1d72a83du,0x2556c453u,0x2cd2925eu) GI_ENTRY(27,0x342e4e68u,0x3c0a4673u,0x3dab3caeu,0x3e6fb6ceu)
                GI_ENTRY(28,0x3d933cb2u,0x5c7afd6du,0x5caf1d79u,0x5c82fd60u) GI_ENTRY(29,0x5cbb0d43u,0x641e9711u,0x6472c315u,0x6446a2f7u)
                GI_ENTRY(30,0x63fe78e2u,0xe227416u,0x1733483cu,0x1cd64232u) GI_ENTRY(31,0x247e484au,0x2d2ace82u,0x361f78ccu,0x3e2b90ecu)
            }
            break;
        case 11:
            switch (i & 31) {
                GI_ENTRY(0,0x4512f8cfu,0x4b5e0493u,0x463bc318u,0x5c02b146u) GI_ENTRY(1,0x5c3ed352u,0x5c6ae74cu,0x5cd31741u,0x5e17d37bu)
                GI_ENTRY(2,0x637626ceu,0x638228c7u,0x635e14bdu,0x454f40cu) GI_ENTRY(3,0x5c12c11u,0x14b5b81eu,0x1d4e5c6au,0x260b0e8cu)
                GI_ENTRY(4,0x344668a2u,0x3d4310eau,0x44eaecf3u,0x4d272b34u) GI_ENTRY(5,0x53aa52ffu,0x5bd2913au,0x5c0ab146u,0x5c3ecd46u)
                GI_ENTRY(6,0x5c86e929u,0x5d2b3f3du,0x5d9f7d47u,0x5db78742u) GI_ENTRY(7,0x5daf8541u,0x3a47200u,0x5fcc000u,0xd6cb000u)
                GI_ENTRY(8,0x14c09c01u,0x176cf003u,0x5bd2913fu,0x5c12b952u) GI_ENTRY(9,0x5c1ec35bu,0x5cd3072cu,0x5d0b2331u,0x5d2f3731u)
                GI_ENTRY(10,0x5d434741u,0x530aa00u,0x7e10801u,0xf10ec01u) GI_ENTRY(11,0x1690da01u,0x1ca09001u,0x5c0eb95bu,0x5c6af179u)
                GI_ENTRY(12,0x5cab198eu,0x5cdf2f8du,0x5cf3235au,0x5ccf0337u) GI_ENTRY(13,0x5ceb0f36u,0x632e02e8u,0x646ee199u,0x57cb800u)
                GI_ENTRY(14,0xcb0a201u,0x141c8e00u,0x17950601u,0x1d54aa00u) GI_ENTRY(15,0x5c62f17fu,0x5cf74db0u,0x5d7b9dd6u,0x5d9fa7cau)
                GI_ENTRY(16,0x5d5f6f94u,0x5cf31d56u,0x5d032556u,0x6376330cu) GI_ENTRY(17,0x653355d9u,0x5acc401u,0xcc4ac01u,0x14a0aa01u)
                GI_ENTRY(18,0x1c409e01u,0x1e00d201u,0x5c9b1797u,0x5d5f91d8u) GI_ENTRY(19,0x6305ff06u,0x63160300u,0x5db7abbfu,0x5d3b4f80u)
                GI_ENTRY(20,0x5d43537du,0x63ae5b27u,0x659799ffu,0x530ba01u) GI_ENTRY(21,0xcc4b601u,0x14a4b802u,0x1ca4c002u,0x1f813805u)
                GI_ENTRY(22,0x5c62f386u,0x5d3779cdu,0x5ddfe1feu,0x5df3e1f1u) GI_ENTRY(23,0x5d7785afu,0x5d033174u,0x5d83839eu,0x641aa757u)
                GI_ENTRY(24,0x6b01f316u,0x4d8b601u,0xc70b001u,0x1428ae02u) GI_ENTRY(25,0x1c28ba03u,0x249ce807u,0x5c92fb5au,0x5d135187u)
                GI_ENTRY(26,0x5dabafb1u,0x631e00e6u,0x63b652fau,0x649ecb03u) GI_ENTRY(27,0x64d6e703u,0x649ac0f5u,0x5d1f5b8eu,0x5db3bbbdu)
                GI_ENTRY(28,0x631e06edu,0x638a44ffu,0x64269d18u,0x64b6ed2bu) GI_ENTRY(29,0x64daff2du,0x64baed24u,0x5d3b7399u,0x5dafb9b7u)
                GI_ENTRY(30,0x632a0ceeu,0x639248feu,0x64169718u,0x647ed32cu) GI_ENTRY(31,0x64a2e730u,0x648edd2cu,0x5d13598au,0x5d7b9ba6u)
            }
            break;
        case 12:
            switch (i & 31) {
                GI_ENTRY(0,0x5e07edc1u,0x635e28ecu,0x63d26d03u,0x642ea51au) GI_ENTRY(1,0x644ab521u,0x6446b520u,0x5cd73378u,0x5d336d91u)
                GI_ENTRY(2,0x5da3ada1u,0x632e0cdeu,0x639648f3u,0x63ea7d09u) GI_ENTRY(3,0x64068d10u,0x63fa890fu,0x65273b87u,0x64369f2cu)
                GI_ENTRY(4,0x63be590cu,0x636a24f6u,0x5e2fe7bfu,0x636e3f06u) GI_ENTRY(5,0x63d27718u,0x63ce7512u,0x63aa5b00u,0x637a3ef2u)
                GI_ENTRY(6,0x65575992u,0x6462bd36u,0x63f27918u,0x63a24902u) GI_ENTRY(7,0x63521aedu,0x63864d09u,0x63f28d1eu,0x63e68314u)
                GI_ENTRY(8,0x63ca710au,0x639e56fbu,0x65736b9au,0x6476cb3bu) GI_ENTRY(9,0x6402851du,0x63b25307u,0x636224f2u,0x6392550du)
                GI_ENTRY(10,0x63f68f21u,0x63f68f1bu,0x63ce750au,0x639e54fau) GI_ENTRY(11,0x65676397u,0x647acf3cu,0x640e8b1du,0x63c25d0bu)
                GI_ENTRY(12,0x636e2cf4u,0x638a510cu,0x63e6891fu,0x63ea8515u) GI_ENTRY(13,0x63be6b07u,0x639e56fbu,0x656f6797u,0x646ac337u)
                GI_ENTRY(14,0x6406871cu,0x63ae5105u,0x636628f2u,0x636e3f04u) GI_ENTRY(15,0x63d27918u,0x63d67b14u,0x63aa5f02u,0x63763ef2u)
                GI_ENTRY(16,0x65575991u,0x6462bd35u,0x63ea7515u,0x639a4501u) GI_ENTRY(17,0x63561ef0u,0x633a1cf5u,0x639a570au,0x63924f01u)
                GI_ENTRY(18,0x636230f0u,0x633e18e4u,0x652b4189u,0x642e9d27u) GI_ENTRY(19,0x63c25b0cu,0x636624f5u,0x632e02e3u,0x5dcbcfbfu)
                GI_ENTRY(20,0x632e12efu,0x63220ae7u,0x5df3e1afu,0x5dabb194u) GI_ENTRY(21,0x64c30172u,0x63b2510du,0x634a10f0u,0x5df7c5b7u)
                GI_ENTRY(22,0x5d73778eu,0x5bbe7917u,0x5bd28115u,0x5bde8917u) GI_ENTRY(23,0x54ce965cu,0x5506b462u,0x54dea05eu,0x5ce33ba1u)
                GI_ENTRY(24,0x5d537fc5u,0x5d034da9u,0x6456c782u,0x645ad190u) GI_ENTRY(25,0x543c9c56u,0x54ccbc64u,0x54a8bc65u,0x54f4c268u)
                GI_ENTRY(26,0x54e8c872u,0x54f4b88bu,0x5578dea8u,0x55a8f6b6u) GI_ENTRY(27,0x55b0f6c2u,0x55d0fcb5u,0x55a8f49eu,0x54e4d892u)
                GI_ENTRY(28,0x54b4c470u,0x55a8e8ceu,0x55f508deu,0x56412cf6u) GI_ENTRY(29,0x56c138f7u,0x56891aeau,0x55fd12c5u,0x5540f2a6u)
                GI_ENTRY(30,0x5518dc96u,0x560d0ac0u,0x56b538efu,0x56c96323u) GI_ENTRY(31,0x56995f2cu,0x56314b14u,0x55f134f0u,0x5570fac0u)
            }
            break;
        case 13:
            switch (i & 31) {
                GI_ENTRY(0,0x54f8e6abu,0x5698faaeu,0x56c926dbu,0x575d78edu) GI_ENTRY(1,0x570d7b2du,0x564d6b06u,0x55d934dcu,0x5530f4abu)
                GI_ENTRY(2,0x54b4ce89u,0x54bcd689u,0x549cd29au,0x55710ea9u) GI_ENTRY(3,0x55392abau,0x5508faacu,0x5460d899u,0x4ffd72ffu)
                GI_ENTRY(4,0x4f494ec9u,0x63e67b2cu,0x64128b38u,0x5db3978cu) GI_ENTRY(5,0x5d2f275cu,0x5d4f5f6cu,0x5c76bb24u,0x5d375b6cu)
                GI_ENTRY(6,0x5c228d14u,0x5d1f5168u,0x5c36a523u,0x6446c755u) GI_ENTRY(7,0x649ae159u,0x635a26f2u,0x5e73f7a8u,0x632a06dcu)
                GI_ENTRY(8,0x5d936b67u,0x5e1be9a5u,0x5d23294du,0x5e03dd9fu) GI_ENTRY(9,0x5d0f2b56u,0x6472e562u,0x64d70967u,0x638a48fdu)
                GI_ENTRY(10,0x637620e2u,0x63662ee9u,0x5e03b584u,0x634e20e3u) GI_ENTRY(11,0x5d93736bu,0x634218dfu,0x5d8b7974u,0x648ef969u)
                GI_ENTRY(12,0x64eb1770u,0x63aa5d05u,0x639234eau,0x638240f0u) GI_ENTRY(13,0x5e2fd18eu,0x637a3ceeu,0x5dd39d7bu,0x63622ee6u)
                GI_ENTRY(14,0x5dcfa587u,0x649aff6bu,0x64f31b6eu,0x63ba6707u) GI_ENTRY(15,0x639232e8u,0x63964ef6u,0x5e3bd993u,0x638242eeu)
                GI_ENTRY(16,0x5dcf9d7bu,0x636a32e7u,0x5dbf9d7fu,0x648ef969u) GI_ENTRY(17,0x64eb176eu,0x63b66507u,0x638a2ee8u,0x63964ef7u)
                GI_ENTRY(18,0x5e2fd592u,0x637a3cebu,0x5dd7a17eu,0x63622ee6u) GI_ENTRY(19,0x5dd7ab8au,0x6482f165u,0x64d70b69u,0x639a50ffu)
                GI_ENTRY(20,0x63822ae6u,0x637a3cefu,0x5e23cb8eu,0x63622ee6u) GI_ENTRY(21,0x5db38b75u,0x635224e0u,0x5da78d7bu,0x644ecf57u)
                GI_ENTRY(22,0x64c2fd65u,0x637238f8u,0x635a10ddu,0x634a1ce3u) GI_ENTRY(23,0x5dcf977cu,0x63320edbu,0x5d675964u,0x631e02d4u)
                GI_ENTRY(24,0x5d5f616du,0x5caf1d6au,0x5cdf3d79u,0x5c8f0f6au) GI_ENTRY(25,0x640a8d09u,0x64229d0fu,0x64169308u,0x64129309u)
                GI_ENTRY(26,0x5c5aeb52u,0x5c970f65u,0x5c46e156u,0x63863ce1u) GI_ENTRY(27,0x63ce6af8u,0x63de72fau,0x63de74fcu,0x5c66e13cu)
                GI_ENTRY(28,0x5cf73151u,0x5d03394eu,0x54ea9a50u,0x5536c657u) GI_ENTRY(29,0x551eb854u,0x55fb5ec4u,0x562f7ccau,0x562f74c4u)
                GI_ENTRY(30,0x5beaa557u,0x5db3c7f4u,0x6462e385u,0x6412a761u) GI_ENTRY(31,0x5d2b5594u,0x5bea6af6u,0x5bbe46d9u,0x5bbe48ddu)
            }
            break;
        case 14:
            switch (i & 31) {
                GI_ENTRY(0,0x5c2acd6bu,0x5cf74fafu,0x5dd7d9f3u,0x5dd7cfdfu) GI_ENTRY(1,0x5d0f3d7au,0x5c66c72du,0x5c3ea311u,0x5c62bf27u)
                GI_ENTRY(2,0x5bfeb35cu,0x5c7aff83u,0x5cff4da4u,0x5d1b5598u) GI_ENTRY(3,0x5cd71b67u,0x5c8ee53fu,0x5cd30950u,0x5e03d1cfu)
                GI_ENTRY(4,0x64d71badu,0x65234bd2u,0x44f99a63u,0x4559eac0u) GI_ENTRY(5,0x4555ecc4u,0x455deec4u,0x44f99a63u,0x118f633u)
                GI_ENTRY(6,0x4551e8c1u,0xf8d638u,0x455deec5u,0x4569f4c7u) GI_ENTRY(7,0x45019e64u,0xb09e20u,0x4549e2c0u,0xa49620u)
                GI_ENTRY(8,0x456dfacbu,0x455decc3u,0x45019e64u,0x645c14u) GI_ENTRY(9,0x4561f2c8u,0x645a14u,0x4569f8cau,0x4561f0c5u)
                GI_ENTRY(10,0x4505a265u,0x3c360du,0x4561eec3u,0x845a16u) GI_ENTRY(11,0x4569f6c8u,0x456df8c8u,0x4515a866u,0x2c260cu)
                GI_ENTRY(12,0x4561f2c7u,0x242209u,0x4569f6c8u,0x456dfacdu) GI_ENTRY(13,0x4515a865u,0x1c1a08u,0x4561f0c4u,0x302a11u)
                GI_ENTRY(14,0x4571facbu,0x4571fccbu,0x4521b069u,0x201c09u) GI_ENTRY(15,0x4571facau,0x30240cu,0x4575fac8u,0x457a00cdu)
                GI_ENTRY(16,0x451dae68u,0x2c240fu,0x457a02cfu,0x2c2610u) GI_ENTRY(17,0x458204ccu,0x458206d0u,0x4525ae67u,0x504220u)
                GI_ENTRY(18,0x457e04cfu,0x4c4221u,0x458608d1u,0x457e02cdu) GI_ENTRY(19,0x4525b269u,0x504823u,0x458608d3u,0x403a1du)
                GI_ENTRY(20,0x45920ed2u,0x45a61cdbu,0x4535ba69u,0x3c381cu) GI_ENTRY(21,0x459210d6u,0x383419u,0x459a14d6u,0x459a16d9u)
                GI_ENTRY(22,0x4545c26du,0x3c3c1eu,0x45aa1cd8u,0x58542au) GI_ENTRY(23,0x45a61edbu,0x45aa20dcu,0x4551ca6du,0x746c36u)
                GI_ENTRY(24,0x45ba2ae3u,0x807c3eu,0x45b222dbu,0x45c630e4u) GI_ENTRY(25,0x4561d26fu,0xac9645u,0x45c632e5u,0xd4c062u)
                GI_ENTRY(26,0x45da3eeau,0x45da3eecu,0x457de475u,0x128f469u) GI_ENTRY(27,0x45d638e7u,0xbcbc56u,0x45ea4af0u,0x45fa52f3u)
                GI_ENTRY(28,0x4595f079u,0x1d1aacau,0x45f64ef3u,0x11d2e86u) GI_ENTRY(29,0x461262fbu,0x460e5efau,0x45c2087cu,0x17182aau)
                GI_ENTRY(30,0x462e7101u,0x199c6beu,0x4646850cu,0x464e890fu) GI_ENTRY(31,0x45f62887u,0x26e511bu,0x46729f17u,0x1fe12f9u)
            }
            break;
        case 15:
            switch (i & 31) {
                GI_ENTRY(0,0x46669b17u,0x4676a51eu,0x46324a8eu,0x28e8b44u) GI_ENTRY(1,0x46b6cb2bu,0x97a473fu,0x46b2cb2cu,0x46c6d735u)
                GI_ENTRY(2,0x469688a0u,0x413e3ffu,0x46f6f53du,0x3a785c1u) GI_ENTRY(3,0x472b1955u,0x4737215cu,0x470accb5u,0xb36f78cu)
                GI_ENTRY(4,0x47874f67u,0xae2ab5bu,0x47a76979u,0x47c77f8au) GI_ENTRY(5,0x47ab28cau,0x12460d1eu,0x4c21e2cfu,0x12520d1cu)
                GI_ENTRY(6,0x4c39f8dfu,0x4c41fce4u,0x4c41d878u,0x136713a9u) GI_ENTRY(7,0x4caa3af6u,0x132ef79au,0x4cbe4d08u,0x4cc65513u)
                GI_ENTRY(8,0x4cd62e90u,0x1a8a5b48u,0x4d56a92au,0x1a7a5543u) GI_ENTRY(9,0x4d8ed54au,0x4d9ee15au,0x4dbebcbau,0x225e2318u)
                GI_ENTRY(10,0x4e6f5f7eu,0x21fde306u,0x4eb393a9u,0x4eaf97bcu) GI_ENTRY(11,0x4f2398fcu,0x238341bfu,0x540e38ffu,0x239f61c0u)
                GI_ENTRY(12,0x542a531du,0x54325b2au,0x54a272b0u,0x2b06d17bu) GI_ENTRY(13,0x554b0760u,0x2b1ecf89u,0x55833792u,0x557b35a1u)
                GI_ENTRY(14,0x56336b01u,0x32aa854au,0x5b9e24ffu,0x32c28f51u) GI_ENTRY(15,0x5bca4b28u,0x5bb63f2bu,0x5c7692d2u,0x3a7e3740u)
                GI_ENTRY(16,0x5d4b3f90u,0x3a5e1b27u,0x5d6359c0u,0x5d333fbdu) GI_ENTRY(17,0x639e32ddu,0x4259e749u,0x642ea761u,0x3c77a1f8u)
                GI_ENTRY(18,0x643ab57bu,0x63e67d60u,0x445b67fau,0x445b65f3u) GI_ENTRY(19,0x4b8e76c2u,0x4bb303a1u,0x4bf333c9u,0x4c1b4bc2u)
                GI_ENTRY(20,0x4c3b51b4u,0x4c17299du,0x4bd29ed2u,0x4be735c8u) GI_ENTRY(21,0x4c335dcbu,0x4c5f89d2u,0x4c6f9bcfu,0x4c5b71aeu)
                GI_ENTRY(22,0x4c26dadbu,0x4c2f7dedu,0x4c7fc3eeu,0x525dfb11u) GI_ENTRY(23,0x4cc7e9efu,0x4cabb1c9u,0x4cc34d04u,0x5239ed12u)
                GI_ENTRY(24,0x52721516u,0x528e2918u,0x529a391au,0x528e10fcu) GI_ENTRY(25,0x52de40a1u,0x52620b12u,0x52a6412cu,0x52c67133u)
                GI_ENTRY(26,0x52d28f20u,0x52c65303u,0x5a36468eu,0x528e1f21u) GI_ENTRY(27,0x52de6b2cu,0x530a9f46u,0x5312c937u,0x52fe8119u)
                GI_ENTRY(28,0x62565c89u,0x52be3b22u,0x53228b45u,0x534abd52u) GI_ENTRY(29,0x534ac939u,0x53328320u,0x64160069u,0x52da2f1eu)
                GI_ENTRY(30,0x5356894cu,0x5372a34fu,0x53769b3fu,0x5346651fu) GI_ENTRY(31,0x5e4dc0e6u,0x52de1521u,0x53565942u,0x537e7942u)
            }
            break;
        case 16:
            switch (i & 31) {
                GI_ENTRY(0,0x53727735u,0x53565323u,0x5565e2b2u,0x52b1e500u) GI_ENTRY(1,0x5332231fu,0x535a4d2bu,0x53564924u,0x533a2b08u)
                GI_ENTRY(2,0x4e9e9aa7u,0x4caf1f81u,0x52e1ef09u,0x53122116u) GI_ENTRY(3,0x531e210du,0x4ddff9fdu,0x4d095439u,0x540ca23eu)
                GI_ENTRY(4,0x5494d274u,0x5540f6aeu,0x565912d9u,0x55a4fcd2u) GI_ENTRY(5,0x5470bc8bu,0x54c4b85fu,0x551cee9cu,0x567d1ad4u)
                GI_ENTRY(6,0x577134fcu,0x56c11cebu,0x5538d4a7u,0x5518d057u) GI_ENTRY(7,0x561100a4u,0x571d3adbu,0x5c38b287u,0x5c8ca886u)
                GI_ENTRY(8,0x5654f8bau,0x5514d252u,0x55b502a5u,0x573136dau) GI_ENTRY(9,0x5c80bc84u,0x5d2cc086u,0x57a91aacu,0x6a8dfff3u)
                GI_ENTRY(10,0x54d4d059u,0x557cf293u,0x570532ddu,0x5c34b27au) GI_ENTRY(11,0x5c74ba7du,0x5699009fu,0x5498ba59u,0x5530ea8eu)
                GI_ENTRY(12,0x564118cbu,0x56f948e2u,0x57193cd3u,0x5560e480u) GI_ENTRY(13,0x4f794884u,0x5460be78u,0x550cecadu,0x55dd14b9u)
                GI_ENTRY(14,0x55c50ab1u,0x5474ca81u,0x540e2233u,0x544e4236u) GI_ENTRY(15,0x545a4636u,0x54122230u,0x44e99262u,0x453ddabbu)
                GI_ENTRY(16,0x4541dcbcu,0x4545e0bdu,0x44ed9462u,0x453ddcbcu) GI_ENTRY(17,0x11cf833u,0x4541dcbcu,0xf4d638u,0x4541dcbcu)
                GI_ENTRY(18,0x44e99261u,0x453ddcbcu,0xb09e20u,0x4541debdu) GI_ENTRY(19,0xa89620u,0x4545e0beu,0x44e59261u,0x453ddcbcu)
                GI_ENTRY(20,0x645c14u,0x4545e0beu,0x645c14u,0x4545e0beu) GI_ENTRY(21,0x44e99462u,0x453ddcbcu,0x3c380eu,0x453ddcbcu)
                GI_ENTRY(22,0x40380du,0x4545debdu,0x44e99262u,0x4541debdu) GI_ENTRY(23,0x3c3415u,0x4541dcbcu,0x3c3415u,0x4541debdu)
                GI_ENTRY(24,0x44e99262u,0x4541debcu,0x201a08u,0x4545e0beu) GI_ENTRY(25,0x201c09u,0x4545e0beu,0x44ed9462u,0x4541e0beu)
                GI_ENTRY(26,0x201c09u,0x4541debdu,0x30240cu,0x4549e2beu) GI_ENTRY(27,0x44ed9462u,0x453ddcbcu,0x28220eu,0x4541dcbcu)
                GI_ENTRY(28,0x2c2610u,0x4545debdu,0x44e99262u,0x4541dcbcu) GI_ENTRY(29,0xac8845u,0x4545debdu,0x443c1eu,0x4545debdu)
                GI_ENTRY(30,0x44e99262u,0x4541debdu,0x645a2cu,0x4541debdu) GI_ENTRY(31,0x484221u,0x4549e2bfu,0x44f19864u,0x4545e0beu)
            }
            break;
        case 17:
            switch (i & 31) {
                GI_ENTRY(0,0x343219u,0x4545debdu,0x745220u,0x4549e2bfu) GI_ENTRY(1,0x44f19863u,0x4541debdu,0x403e1eu,0x4545debdu)
                GI_ENTRY(2,0x444221u,0x4545e0beu,0x44f19863u,0x4541e0beu) GI_ENTRY(3,0x64602fu,0x4541debcu,0x7c7a3du,0x4545e0beu)
                GI_ENTRY(4,0x44e99462u,0x4541debdu,0xd4ba59u,0x4549e2c0u) GI_ENTRY(5,0x108dc71u,0x4549e2beu,0x44f59a64u,0x4541debdu)
                GI_ENTRY(6,0xf0e067u,0x4549e2bfu,0xb8b854u,0x4555e8c3u) GI_ENTRY(7,0x44f19663u,0x4545e0beu,0x16156a0u,0x454de6c1u)
                GI_ENTRY(8,0x1213288u,0x4551e6c1u,0x44f59a64u,0x4549e2c0u) GI_ENTRY(9,0x1b9b0bbu,0x4549e2bfu,0x20a20efu,0x4559ecc5u)
                GI_ENTRY(10,0x44f99c66u,0x454de6c1u,0x1fdfeecu,0x4551e8c2u) GI_ENTRY(11,0x1f610f1u,0x4555eac4u,0x44f99e67u,0x4551eac3u)
                GI_ENTRY(12,0x3370d83u,0x4549e4c0u,0x2a2c560u,0x4559eec6u) GI_ENTRY(13,0x44fda067u,0x4551eac3u,0xa2a1110u,0x455df2c8u)
                GI_ENTRY(14,0x3cbc5e4u,0x4565f4cau,0x4501a269u,0x455df4c9u) GI_ENTRY(15,0xb1eeb83u,0x4565f8cbu,0xafabf6bu,0x4569f8cbu)
                GI_ENTRY(16,0x44fda269u,0x456dfecfu,0x12360513u,0x4569faccu) GI_ENTRY(17,0x1242091bu,0x457a02d1u,0x450dae6du,0x457602d2u)
                GI_ENTRY(18,0x1312e394u,0x45820ad5u,0x133f05a5u,0x459614dbu) GI_ENTRY(19,0x451db872u,0x45820ad6u,0x1a764d3eu,0x459a18deu)
                GI_ENTRY(20,0x1a725541u,0x45ba2eeau,0x4531c679u,0x45a224e4u) GI_ENTRY(21,0x2211eb07u,0x45c63af1u,0x2201e507u,0x45f65901u)
                GI_ENTRY(22,0x4539cc7du,0x45c63ef4u,0x237337bbu,0x460e6b0cu) GI_ENTRY(23,0x235f2fb7u,0x465e9d28u,0x453dd482u,0x4602690bu)
                GI_ENTRY(24,0x2af6cb79u,0x4676b335u,0x2afacd7eu,0x472b2977u) GI_ENTRY(25,0x4549e88eu,0x461e8119u,0x32a6854cu,0x47433f85u)
                GI_ENTRY(26,0x32966f4bu,0x4c6a250cu,0x44f1ba7cu,0x46329b29u) GI_ENTRY(27,0x3a62332cu,0x4c0deeefu,0x3a4e1522u,0x4df72fa1u)
                GI_ENTRY(28,0x447d8e6du,0x453e12e1u,0x4229df12u,0x47677baau) GI_ENTRY(29,0x3c2b93fcu,0x53da2b22u,0x43b731bau,0x43ab1fafu)
                GI_ENTRY(30,0x4ba2b0c3u,0x4c0b214bu,0x4c636791u,0x4c8795b7u) GI_ENTRY(31,0x4c8fadb5u,0x4c676782u,0x4bfae8d9u,0x4c635b6au)
            }
            break;
        case 18:
            switch (i & 31) {
                GI_ENTRY(0,0x4c9bb5bcu,0x4cdfe5e8u,0x4cd7d5e2u,0x4cbbadaau) GI_ENTRY(1,0x4c6f56f6u,0x4cebf79du,0x529a16fdu,0x52a62728u)
                GI_ENTRY(2,0x52a61d37u,0x529202f4u,0x529e0296u,0x52ee6cebu) GI_ENTRY(3,0x53129330u,0x53127d73u,0x52fe5f66u,0x52e2412du)
                GI_ENTRY(4,0x536ec4b4u,0x53d73736u,0x53cf1f75u,0x5392e5bau) GI_ENTRY(5,0x536eabc9u,0x5346816au,0x54cbf0ebu,0x59f5790cu)
                GI_ENTRY(6,0x53b6b3a3u,0x5b8a787eu,0x5a359108u,0x540ecb96u) GI_ENTRY(7,0x5c36467du,0x54ab1bbfu,0x544ad576u,0x576b66e3u)
                GI_ENTRY(8,0x5c05fab9u,0x56a7bf9eu,0x55675591u,0x54b6f783u) GI_ENTRY(9,0x545abf45u,0x559268a7u,0x5642ed15u,0x55bf1156u)
                GI_ENTRY(10,0x550aed66u,0x5482c95eu,0x542a9f32u,0x540da06eu) GI_ENTRY(11,0x54a626c9u,0x54ea9f22u,0x549eaf40u,0x543aa13bu)
                GI_ENTRY(12,0x53e26b1fu,0x4e9dd25eu,0x5430ca53u,0x5478c678u) GI_ENTRY(13,0x54fcea9au,0x5598eaaeu,0x54c0d8a7u,0x4f8160f0u)
                GI_ENTRY(14,0x55acdc57u,0x558ce88cu,0x561508aeu,0x5660feb0u) GI_ENTRY(15,0x55a4f0adu,0x543cc285u,0x55d0dc57u,0x566d009du)
                GI_ENTRY(16,0x570910acu,0x56e52cc6u,0x562508bdu,0x54b4d08au) GI_ENTRY(17,0x553cd658u,0x568d0690u,0x56e11eb4u,0x571928cau)
                GI_ENTRY(18,0x566920cau,0x5474d282u,0x7514d0cau,0x5514ea62u) GI_ENTRY(19,0x56190697u,0x56e910a4u,0x56fd24c4u,0x565112b2u)
                GI_ENTRY(20,0x5490d47fu,0x55912257u,0x56551888u,0x55d8fea4u) GI_ENTRY(21,0x56450abdu,0x559d02a1u,0x5424be79u,0x5659a85eu)
                GI_ENTRY(22,0x54c0da72u,0x5560f09bu,0x556cf09cu,0x54d0e0a3u) GI_ENTRY(23,0x4f6d66deu,0x34049001u,0x2564a805u,0x34489a00u)
                GI_ENTRY(24,0x25648c01u,0x540e2434u,0x3480a401u,0x260ca400u) GI_ENTRY(25,0x54524437u,0x34ecc001u,0x26ccc800u,0x54524436u)
                GI_ENTRY(26,0x35ed0204u,0x2cbcb202u,0x541e2831u,0x3c10ce07u) GI_ENTRY(27,0x34e1020cu,0x4cb1a4a3u,0x4cb1a4a3u,0x4cb1a4a3u)
                GI_ENTRY(28,0x118f633u,0x4cada2a2u,0x4cada2a2u,0x4cb1a4a3u) GI_ENTRY(29,0xb09c21u,0x4cb1a4a4u,0x4cb1a4a4u,0x4cada2a2u)
                GI_ENTRY(30,0x645c14u,0x4cb1a4a3u,0x4cb1a4a3u,0x4cb1a4a3u) GI_ENTRY(31,0x40380eu,0x4cb1a6a4u,0x4cb1a4a3u,0x4cb1a4a3u)
            }
            break;
        case 19:
            switch (i & 31) {
                GI_ENTRY(0,0x302c0eu,0x4cb1a6a4u,0x4cb1a4a4u,0x4cb5a8a6u) GI_ENTRY(1,0x28220bu,0x4cb5a6a4u,0x4cb1a4a4u,0x4cb5a6a4u)
                GI_ENTRY(2,0x241e0au,0x4cb1a6a4u,0x4cb1a6a4u,0x4cb5a8a5u) GI_ENTRY(3,0x2c260fu,0x4cb5a8a6u,0x4cb9aaa6u,0x4cb9a8a6u)
                GI_ENTRY(4,0xc0904cu,0x4cb5a8a5u,0x4cb9aaa6u,0x4cb9aaa7u) GI_ENTRY(5,0x544e26u,0x4cb1a6a4u,0x4cbdaca8u,0x4cb9aca8u)
                GI_ENTRY(6,0x3c381cu,0x4cbdaca8u,0x4cbdaea9u,0x4cbdaea9u) GI_ENTRY(7,0x484622u,0x4cc1aea9u,0x4cbdaca8u,0x4cc1aea9u)
                GI_ENTRY(8,0xf8c463u,0x4cc5b2abu,0x4cbdaea9u,0x4cc1b0aau) GI_ENTRY(9,0x159047du,0x4cc5b2abu,0x4cc5b4acu,0x4cc5b4acu)
                GI_ENTRY(10,0x12d107eu,0x4cc9b6aeu,0x4ccdb8afu,0x4ccdb8afu) GI_ENTRY(11,0x22df2ecu,0x4cd1bab0u,0x4cd5bcb2u,0x4cd5beb2u)
                GI_ENTRY(12,0x2825116u,0x4cddc4b6u,0x4cddc2b5u,0x4cd9c2b4u) GI_ENTRY(13,0x25e4516u,0x4ce9ccbau,0x4ce9ccbau,0x4cedccbbu)
                GI_ENTRY(14,0x3773ba2u,0x4cf1d0bdu,0x4cf5d4beu,0x4cf9d6c0u) GI_ENTRY(15,0xa965938u,0x4d05e0c5u,0x4d0de4c7u,0x4d0de4c8u)
                GI_ENTRY(16,0xb6729a3u,0x4d1deeceu,0x4d25f6d2u,0x4d31fcd6u) GI_ENTRY(17,0x1292513cu,0x4d4a0cdfu,0x4d5214e3u,0x4d4e12e1u)
                GI_ENTRY(18,0x139349c9u,0x4d8636f7u,0x4d923efbu,0x4d9a46ffu) GI_ENTRY(19,0x1aeeab6fu,0x4dd26d14u,0x4dea7d1eu,0x4dfa8723u)
                GI_ENTRY(20,0x22562124u,0x4e4abf43u,0x4e6ad550u,0x4e82e559u) GI_ENTRY(21,0x23df81e1u,0x4f1f4f95u,0x4f5777abu,0x4f6b85b3u)
                GI_ENTRY(22,0x2b3af792u,0x54422310u,0x54724322u,0x54824f28u) GI_ENTRY(23,0x32e6eb5fu,0x557af989u,0x55bf29a4u,0x55e341b1u)
                GI_ENTRY(24,0x3a92a534u,0x5bd2392fu,0x5c126548u,0x5c166749u) GI_ENTRY(25,0x4252192cu,0x5de3a1fbu,0x6321f310u,0x6311e509u)
                GI_ENTRY(26,0x4a19d902u,0x4bceb8f2u,0x4beee0fbu,0x4bbac6e8u) GI_ENTRY(27,0x4b93199bu,0x4baf1fcdu,0x4b82f9bau,0x4c0759e0u)
                GI_ENTRY(28,0x5221b903u,0x4c16e924u,0x4c471f1bu,0x4c07070bu) GI_ENTRY(29,0x4bcb55d4u,0x4bf775d9u,0x4c1b87e6u,0x5229cb01u)
                GI_ENTRY(30,0x523dd113u,0x4c672143u,0x4c97693fu,0x4c634f30u) GI_ENTRY(31,0x4c078fe5u,0x5221e50eu,0x5235ed17u,0x5249fd26u)
            }
            break;
        case 20:
            switch (i & 31) {
                GI_ENTRY(0,0x525df931u,0x4cd3716au,0x4d13c379u,0x4ce3a55bu) GI_ENTRY(1,0x5225ef0cu,0x52461b1bu,0x525e2d1eu,0x526e213cu)
                GI_ENTRY(2,0x52822160u,0x52b20adau,0x52d218cfu,0x52d616c9u) GI_ENTRY(3,0x52461708u,0x52663f1bu,0x527e4d33u,0x52925377u)
                GI_ENTRY(4,0x52aa319du,0x53a7812du,0x5376a0ecu,0x535e6cd5u) GI_ENTRY(5,0x52663511u,0x528a4b40u,0x52a26952u,0x52b65779u)
                GI_ENTRY(6,0x52ce458du,0x4956e5bdu,0x61ba14a0u,0x54774309u) GI_ENTRY(7,0x541ebae7u,0x52823322u,0x52a6592eu,0x52be654fu)
                GI_ENTRY(8,0x52da596eu,0x52f2578cu,0x4d2e1cb7u,0x5f03d4d7u) GI_ENTRY(9,0x55973efau,0x54aeaed4u,0x52921b0eu,0x52b2432fu)
                GI_ENTRY(10,0x52ce5151u,0x52ee5559u,0x530a5568u,0x54e889deu) GI_ENTRY(11,0x5dd5ad18u,0x55568ce4u,0x548e6ac1u,0x52920b01u)
                GI_ENTRY(12,0x52ba2912u,0x52da3537u,0x52fa3943u,0x531e3948u) GI_ENTRY(13,0x54f9f4ecu,0x54420cb3u,0x4fe3fd3au,0x4cf3bfe8u)
                GI_ENTRY(14,0x52a1f905u,0x52ce1122u,0x52fa1d2au,0x53263735u) GI_ENTRY(15,0x4e2ec4dfu,0x4e7f0efeu,0x4e6ef0e9u,0x4c5f2f81u)
                GI_ENTRY(16,0x4cbb59b0u,0x4d1385d5u,0x4d6ba7e4u,0x4de7bde7u) GI_ENTRY(17,0x4ef1f49fu,0x4f4a2ab0u,0x4e75eca7u,0x54b4b45du)
                GI_ENTRY(18,0x55a0e86au,0x5614fc89u,0x56190480u,0x5598f87au) GI_ENTRY(19,0x5558fa74u,0x54ece25cu,0x548cd04du,0x55d0ea66u)
                GI_ENTRY(20,0x564d0a81u,0x568d2a9du,0x56b934a2u,0x5671269eu) GI_ENTRY(21,0x56412490u,0x557d0281u,0x555cd458u,0x5654f478u)
                GI_ENTRY(22,0x57352a90u,0x574546a4u,0x57053ec0u,0x570144a5u) GI_ENTRY(23,0x56cd309du,0x56250e83u,0x55d8e85cu,0x568d0077u)
                GI_ENTRY(24,0x57512894u,0x57914aa4u,0x57655ab1u,0x578d4ea1u) GI_ENTRY(25,0x57613899u,0x56811c79u,0x55f4ea61u,0x560cfa78u)
                GI_ENTRY(26,0x56a91c92u,0x57153cafu,0x56f144a7u,0x571144afu) GI_ENTRY(27,0x56a1309bu,0x56911a7fu,0x55d1005du,0x5588e275u)
                GI_ENTRY(28,0x56191487u,0x567d2296u,0x56f93299u,0x56e1209au) GI_ENTRY(29,0x56814a88u,0x56653c78u,0x559d125du,0x54acc061u)
                GI_ENTRY(30,0x555ce475u,0x55e8f27au,0x55ccfe76u,0x56010e7du) GI_ENTRY(31,0x564d8683u,0x56319e80u,0x55f98664u,0x54a27e46u)
            }
            break;
        case 21:
            switch (i & 31) {
                GI_ENTRY(0,0x54eaa24cu,0x54a27e46u,0x5512b84fu,0x5546d854u) GI_ENTRY(1,0x550eb84eu,0x5512b64du,0x5552dc54u,0x5512ba4eu)
                GI_ENTRY(2,0x54ae8043u,0x54eea248u,0x54b68644u,0x0u) GI_ENTRY(3,0x801800u,0x0u,0x0u,0x0u)
                GI_ENTRY(4,0x0u,0xf8d638u,0x3c4ca00u,0x0u) GI_ENTRY(5,0x0u,0xac9821u,0x16c5200u,0x0u)
                GI_ENTRY(6,0x0u,0x685e14u,0x2c09c00u,0x0u) GI_ENTRY(7,0x881e00u,0x443c0eu,0x140200u,0x100200u)
                GI_ENTRY(8,0x29ca000u,0x28240au,0x0u,0x2d8b000u) GI_ENTRY(9,0x2b0a800u,0x201e09u,0x0u,0x0u)
                GI_ENTRY(10,0x0u,0x6c4214u,0x0u,0x2a0b000u) GI_ENTRY(11,0x4312000u,0x28220eu,0x2e8ca00u,0x100200u)
                GI_ENTRY(12,0x0u,0x947c41u,0x5b19a00u,0x1b08000u) GI_ENTRY(13,0x354f000u,0x403a1cu,0x1b48200u,0x0u)
                GI_ENTRY(14,0x2e0de00u,0x3c381bu,0x0u,0x37d0600u) GI_ENTRY(15,0x180400u,0x484421u,0x4e18e01u,0xb43400u)
                GI_ENTRY(16,0x180400u,0xc0b85du,0x318fa00u,0x32d0c01u) GI_ENTRY(17,0x4fdac01u,0x15d1c94u,0x300f000u,0xb83a00u)
                GI_ENTRY(18,0x66e3202u,0x1211886u,0x3692801u,0x36d2601u) GI_ENTRY(19,0x180400u,0x15d60a1u,0x69a6803u,0x3814002u)
                GI_ENTRY(20,0x3f97e02u,0x20a32f1u,0xcddce03u,0x54a1005u) GI_ENTRY(21,0x4a5d004u,0x1ddfef2u,0xc95ca05u,0x7df2209u)
                GI_ENTRY(22,0x455b405u,0x3232d96u,0x431c208u,0xd7e3607u) GI_ENTRY(23,0x7cf380du,0xa0e0d0du,0xc49dc0bu,0x14c2100bu)
                GI_ENTRY(24,0xf370e0fu,0xb2f139au,0x1411c40bu,0x163aba11u) GI_ENTRY(25,0x176b5c1bu,0x13825f79u,0x157a7615u,0x1c45f612u)
                GI_ENTRY(26,0x1c25ee14u,0x138359d0u,0x1cbe3a1au,0x1d86a622u) GI_ENTRY(27,0x1eaf3a2du,0x1ae6b56cu,0x1e3b002fu,0x24260e25u)
                GI_ENTRY(28,0x243a1c27u,0x222a0b18u,0x24965435u,0x256ace45u) GI_ENTRY(29,0x2c56443bu,0x23a36dd5u,0x26e3906au,0x2cc68c56u)
                GI_ENTRY(30,0x2f33e68bu,0x2b6b21a5u,0x2d32ca74u,0x345a6e76u) GI_ENTRY(31,0x3703fed0u,0x32b69b60u,0x33c60c78u,0x3cd6d6c8u)
            }
            break;
        case 22:
            switch (i & 31) {
                GI_ENTRY(0,0x4472a4c2u,0x3a764134u,0x35bef6e7u,0x463bd194u) GI_ENTRY(1,0x53c66308u,0x4221db01u,0x0u,0x0u)
                GI_ENTRY(2,0xf41200u,0x0u,0x0u,0x0u) GI_ENTRY(3,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(4,0x43a71db0u,0x0u,0xf81200u,0x0u) GI_ENTRY(5,0x0u,0x740a00u,0x0u,0x0u)
                GI_ENTRY(6,0x0u,0x0u,0x0u,0x4bff2798u) GI_ENTRY(7,0x4c3b55a8u,0x4c6f81b5u,0x4ca3a7b3u,0x4cf3d9bfu)
                GI_ENTRY(8,0x4d0bd5b4u,0x4cf3cd9eu,0x4cbf8f79u,0x0u) GI_ENTRY(9,0x0u,0x780a00u,0x0u,0x1341a00u)
                GI_ENTRY(10,0x0u,0x0u,0x580800u,0x0u) GI_ENTRY(11,0x0u,0x4c1f51a4u,0x4c7b93c3u,0x4cc3bfcbu)
                GI_ENTRY(12,0x4d0ff3d6u,0x529e08eau,0x52b612eau,0x52ae0ce3u) GI_ENTRY(13,0x4d23eba2u,0x0u,0x0u,0x0u)
                GI_ENTRY(14,0x0u,0x80000u,0x0u,0x0u) GI_ENTRY(15,0x0u,0x40000u,0x0u,0x4c83a3c8u)
                GI_ENTRY(16,0x4cdbd3d9u,0x528a02f6u,0x52c626fdu,0x52e63900u) GI_ENTRY(17,0x52fe4afeu,0x53024afcu,0x52de32eau,0x0u)
                GI_ENTRY(18,0x0u,0x13c1e00u,0x0u,0x0u) GI_ENTRY(19,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(20,0x0u,0x4cebebebu,0x52a61afeu,0x52d23b0fu) GI_ENTRY(21,0x53165f17u,0x5352851cu,0x536a991fu,0x537e951au)
                GI_ENTRY(22,0x53527d0du,0x0u,0x0u,0x0u) GI_ENTRY(23,0x7c0c00u,0x0u,0x0u,0x0u)
                GI_ENTRY(24,0x1401e00u,0x0u,0x0u,0x52a62304u) GI_ENTRY(25,0x52e64b16u,0x5336812cu,0x538eb139u,0x53d2d73fu)
                GI_ENTRY(26,0x5402f146u,0x540af147u,0x53e2e13eu,0x0u) GI_ENTRY(27,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(28,0x0u,0x0u,0x40000u,0x0u) GI_ENTRY(29,0x0u,0x510676c6u,0x52f24d11u,0x533e7925u)
                GI_ENTRY(30,0x539ab13au,0x53f2eb56u,0x54632161u,0x54a7476bu) GI_ENTRY(31,0x54b74f6cu,0x5473175du,0x0u,0x0u)
            }
            break;
        case 23:
            switch (i & 31) {
                GI_ENTRY(0,0x0u,0x0u,0x0u,0x0u) GI_ENTRY(1,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(2,0x54d28658u,0x53265b1bu,0x53729932u,0x53e2d354u) GI_ENTRY(3,0x54771b6au,0x54e76377u,0x55276f7au,0x554f7b79u)
                GI_ENTRY(4,0x54f7436au,0x0u,0x0u,0x0u) GI_ENTRY(5,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(6,0x0u,0x0u,0x0u,0x5620c7b2u) GI_ENTRY(7,0x53425522u,0x53a29537u,0x5432d95cu,0x54b7236du)
                GI_ENTRY(8,0x55275777u,0x5583737eu,0x557b657au,0x553f4963u) GI_ENTRY(9,0x0u,0x1542600u,0x0u,0x0u)
                GI_ENTRY(10,0x0u,0x880e00u,0x0u,0x0u) GI_ENTRY(11,0x0u,0x0u,0x534a411fu,0x53ae873au)
                GI_ENTRY(12,0x5436bd55u,0x54bf0b66u,0x55373176u,0x55735175u) GI_ENTRY(13,0x557b4367u,0x552b1954u,0x0u,0x0u)
                GI_ENTRY(14,0x0u,0x0u,0x0u,0x0u) GI_ENTRY(15,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(16,0x53362b11u,0x53965d27u,0x540a9945u,0x548ed155u) GI_ENTRY(17,0x54f70160u,0x5537175eu,0x553f0f50u,0x54e6f140u)
                GI_ENTRY(18,0x0u,0x0u,0x0u,0x8c1000u) GI_ENTRY(19,0x40000u,0x0u,0x0u,0x1642c00u)
                GI_ENTRY(20,0x0u,0x0u,0x52f60902u,0x535e3717u) GI_ENTRY(21,0x53ce732fu,0x543e9940u,0x54a6cd48u,0x54d6d748u)
                GI_ENTRY(22,0x54d2cf3eu,0x548aaf28u,0x0u,0x8c1200u) GI_ENTRY(23,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(24,0x0u,0x1682c00u,0x0u,0x0u) GI_ENTRY(25,0x4d21402fu,0x4d815e36u,0x4d15442fu,0x0u)
                GI_ENTRY(26,0x0u,0x0u,0x0u,0x0u) GI_ENTRY(27,0x0u,0x16c2e00u,0x1703000u,0x1703000u)
                GI_ENTRY(28,0x0u,0x4fe13cd9u,0x5414aa7bu,0x5420b27fu) GI_ENTRY(29,0x5410b086u,0x4ff558edu,0x4fb950ceu,0x4f6142c4u)
                GI_ENTRY(30,0x4eb52ec1u,0x0u,0x40000u,0x0u) GI_ENTRY(31,0x1703000u,0x0u,0x0u,0x0u)
            }
            break;
        case 24:
            switch (i & 31) {
                GI_ENTRY(0,0x901200u,0x0u,0x1783400u,0x5430ac73u) GI_ENTRY(1,0x5450b277u,0x5448b275u,0x5430b072u,0x5418ae6du)
                GI_ENTRY(2,0x5404aa67u,0x4fd14ec8u,0x4f6540bfu,0x0u) GI_ENTRY(3,0x0u,0x1382a00u,0x0u,0x13c2a00u)
                GI_ENTRY(4,0x1382a00u,0x0u,0x17c3600u,0x0u) GI_ENTRY(5,0x0u,0x5488b272u,0x5474b271u,0x5448ae6au)
                GI_ENTRY(6,0x5428aa65u,0x5414aa62u,0x5408a860u,0x5400a861u) GI_ENTRY(7,0x4fbd4ac5u,0x0u,0x0u,0x0u)
                GI_ENTRY(8,0x0u,0x0u,0x0u,0x0u) GI_ENTRY(9,0x0u,0x0u,0x0u,0x54e4ba6fu)
                GI_ENTRY(10,0x5488b66eu,0x5448ae66u,0x540ca65eu,0x5408a65cu) GI_ENTRY(11,0x5400a85eu,0x4fc14ebdu,0x0u,0x0u)
                GI_ENTRY(12,0x0u,0x0u,0x0u,0x1442e00u) GI_ENTRY(13,0x0u,0x0u,0x0u,0x0u)
                GI_ENTRY(14,0x5498b86bu,0x547cb66du,0x5450b068u,0x5428ac63u) GI_ENTRY(15,0x5414aa60u,0x5408aa5eu,0x4ff952bdu,0x4f954cb8u)
                GI_ENTRY(16,0x0u,0x0u,0x0u,0x1483000u) GI_ENTRY(17,0x0u,0x0u,0x1903e00u,0x40000u)
                GI_ENTRY(18,0x0u,0x40000u,0x545cb467u,0x5464b66eu) GI_ENTRY(19,0x5450b66du,0x5434b46bu,0x541cb067u,0x5404ac63u)
                GI_ENTRY(20,0x4fc550c0u,0x4f4d42b4u,0x0u,0x40000u) GI_ENTRY(21,0x0u,0x1944200u,0x9c1800u,0x0u)
                GI_ENTRY(22,0x40000u,0x0u,0x40000u,0x14c3200u) GI_ENTRY(23,0x4fdd52c6u,0x541cb06au,0x5438ba70u,0x5420be72u)
                GI_ENTRY(24,0x5404b26du,0x4fa154c8u,0x4f413eb9u,0x4ec92ca6u) GI_ENTRY(25,0x2aa16cbu,0x20da4b0u,0x4c2ed900u,0x4c52faf6u)
                GI_ENTRY(26,0x4c22eee8u,0x4bd727a7u,0x4c1357d5u,0x523dc117u) GI_ENTRY(27,0x4ccba3f1u,0x4ceb87afu,0x4cdf87a2u,0x4c9b6d8cu)
                GI_ENTRY(28,0x4c2365dfu,0x4c638fe7u,0x527df50bu,0x52a1f905u) GI_ENTRY(29,0x52be0f0du,0x4d67fbdeu,0x4d33cfcau,0x4c5781c9u)
                GI_ENTRY(30,0x4cb7c9f3u,0x5281f912u,0x52a60d0bu,0x52d21d16u) GI_ENTRY(31,0x52d2251cu,0x52da1d0bu,0x52ae04f8u,0x4c5769beu)
            }
            break;
        case 25:
            switch (i & 31) {
                GI_ENTRY(0,0x4cb7c3ebu,0x5292050au,0x52ba18ffu,0x52d61b13u) GI_ENTRY(1,0x52e22d0cu,0x52de2105u,0x52ae06f2u,0x4c4f53afu)
                GI_ENTRY(2,0x4c9791bbu,0x4cdbbdd8u,0x4d2ff7ddu,0x52be10fcu) GI_ENTRY(3,0x52c210f5u,0x52b204e6u,0x4d37c99cu,0x58b62703u)
                GI_ENTRY(4,0x50ce5edeu,0x49537d4au,0x540ca23au,0x54acc44eu) GI_ENTRY(5,0x54b4d057u,0x551cde56u,0x54e0e058u,0x54a0c868u)
                GI_ENTRY(6,0x55c0f895u,0x55b5109du,0x55f51c9au,0x558d0e9du) GI_ENTRY(7,0x558d008cu,0x5528ec76u,0x5480d863u,0x55c100aau)
                GI_ENTRY(8,0x562d1ed3u,0x56ad46d7u,0x566d4ce9u,0x561948d1u) GI_ENTRY(9,0x55cd30c0u,0x55890a98u,0x5550fe91u,0x562512cau)
                GI_ENTRY(10,0x576948d2u,0x5799630eu,0x56d16b23u,0x56815f18u) GI_ENTRY(11,0x566944e1u,0x55950eb5u,0x5508f891u,0x55a0f8d4u)
                GI_ENTRY(12,0x562518fdu,0x57595946u,0x571d816au,0x565d6534u) GI_ENTRY(13,0x55c528f8u,0x557cfcb3u,0x54ace085u,0x5488b280u)
                GI_ENTRY(14,0x551cd6c8u,0x558904e7u,0x54f0f504u,0x54a0e6cfu) GI_ENTRY(15,0x548cda98u,0x5420c082u,0x4f095af8u,0x75cd284au)
                GI_ENTRY(16,0x542e3236u,0x545e4c39u,0x542e3437u,0x3efe0c4au) GI_ENTRY(17,0x3e21d042u,0x37927c68u,0x3d065aa9u,0x440e06a2u)
                GI_ENTRY(18,0x5c5674c7u,0x5d72fcb6u,0x5cfea280u,0x5c4a2c58u) GI_ENTRY(19,0x578bae7eu,0x4419645du,0x44095e5au,0x6b620ee3u)
                GI_ENTRY(20,0x64628cdeu,0x5ea7bb22u,0x5d5ae8cfu,0x5c6a569bu) GI_ENTRY(21,0x44e1d6beu,0x44d5d8c1u,0x6c1e9765u,0x657b61bcu)
                GI_ENTRY(22,0x63fa6935u,0x5e2fb1d2u,0x5d06f36fu,0x457e22e5u) GI_ENTRY(23,0x45ba610eu,0x6c26a177u,0x658b71deu,0x6402754du)
                GI_ENTRY(24,0x5e43c9f6u,0x5d17078au,0x462e6905u,0x4737377eu) GI_ENTRY(25,0x6b7e333cu,0x649ed990u,0x638a2929u,0x5db76fd1u)
                GI_ENTRY(26,0x5cd6df7du,0x4d3e893du,0x558b2badu,0x63b24b41u) GI_ENTRY(27,0x644aad77u,0x63b64d42u,0x63560b20u,0x6352051au)
                GI_ENTRY(28,0x5dcb7de1u,0x5cfefb97u,0x5c76a163u,0x53e21914u) GI_ENTRY(29,0x562b91e6u,0x5caacf85u,0x5d573fc2u,0x5ca6cd83u)
                GI_ENTRY(30,0x5c76a970u,0x5cf2f79au,0x5cc6d986u,0x5c5e9562u) GI_ENTRY(31,0x5bfe573du,0x5426452du,0x55a73fb8u,0x5b760716u)
            }
            break;
        case 26:
            switch (i & 31) {
                GI_ENTRY(0,0x5bc23b32u,0x5b760716u,0x5b760715u,0x5bda4538u) GI_ENTRY(1,0x5bf2513du,0x5bce3b30u,0x5b9a191bu,0x5b746f27u)
                GI_ENTRY(2,0x4e2cc5cau,0x4ce8a380u,0x4c6f55c8u,0x5295df09u) GI_ENTRY(3,0x52e1fb2bu,0x53321141u,0x53c2433cu,0x55229726u)
                GI_ENTRY(4,0x557ab317u,0x551a90feu,0x52b6030cu,0x53022320u) GI_ENTRY(5,0x538a5f4eu,0x54269975u,0x54e6d98eu,0x5573097bu)
                GI_ENTRY(6,0x55870153u,0x552ee337u,0x52d21316u,0x53264527u) GI_ENTRY(7,0x53aa8156u,0x542abd66u,0x549edb86u,0x54f7077cu)
                GI_ENTRY(8,0x54fafb68u,0x54cadd42u,0x52e6210au,0x532a4927u) GI_ENTRY(9,0x537e6d38u,0x53eea34au,0x544acf5cu,0x547adb61u)
                GI_ENTRY(10,0x5486d353u,0x543ab33bu,0x4d6fe7f4u,0x52fa1d07u) GI_ENTRY(11,0x535e5524u,0x53b67d33u,0x53fa9f32u,0x5432b537u)
                GI_ENTRY(12,0x5426ab2fu,0x53ea7f15u,0x75c4a905u,0x2f3a242fu) GI_ENTRY(13,0x3509ac2eu,0x3672664fu,0x3c359c3bu,0x3d3dd640u)
                GI_ENTRY(14,0x2cca2c5eu,0x345a3274u,0x373fdceau,0x3e0f58f2u) GI_ENTRY(15,0x440218a3u,0x544a3e32u,0x54825c35u,0x545a4833u)
            }
            break;
    }
    return uvec4(0);
}

#undef GI_ENTRY

vec4 bakedGiLight(ivec2 origin, int width, int slot) {
    uint block = giBakedIndex(slot >> 6)[(slot >> 4) & 3];
    uint bit = 1u << uint(slot & 15);
    if ((block & bit) == 0u) {
        int row = bakeGiFaceId(origin, width, slot) / 10;
        int nearRows = 6 * NATIVE_GI_NEAR_ROWS;
        int direction = row < nearRows ? row / NATIVE_GI_NEAR_ROWS :
            (row - nearRows) / NATIVE_GI_FAR_ROWS;
        vec3 rgb = direction == 2 ? vec3(0.0048, 0.0062, 0.0090) :
            direction == 3 ? vec3(0.0006, 0.0007, 0.0011) : vec3(0.0035, 0.0042, 0.0059);
        return vec4(rgb, 1.0);
    }
    int index = int(block >> 16u) + nativeGiBitCount(block & (bit - 1u));
    uint bits = giBaked(index >> 2)[index & 3];
    vec3 mantissa = vec3(uvec3(bits, bits >> 9u, bits >> 18u) & 511u);
    return vec4(mantissa * exp2(float(int(bits >> 27u) - 24)), 1.0);
}

ivec3 bakeGiU(int direction) {
    return direction < 2 ? ivec3(0, 1, 0) : ivec3(1, 0, 0);
}

ivec3 bakeGiV(int direction) {
    return direction < 4 ? ivec3(0, 0, 1) : ivec3(0, 1, 0);
}

int bakeGiPatchNeighbor(ivec2 origin, int width, int slot, ivec2 delta) {
    int face = bakeGiFaceId(origin, width, slot);
    if (face < 0) return -1;
    ivec4 p = bakeGiCell(face / 10, face % 10 + 2);
    ivec3 u = bakeGiU(p.w) * delta.x;
    ivec3 v = bakeGiV(p.w) * delta.y;
    int id = repoPoolSolidId(p.xyz);
    if (delta.x != 0 && delta.y != 0) {
        bool crossU = repoPoolSolidId(p.xyz + u) == id && nativeGiIndex(iChannel0, origin, width, p.xyz + u, p.w) >= 0;
        bool crossV = repoPoolSolidId(p.xyz + v) == id && nativeGiIndex(iChannel0, origin, width, p.xyz + v, p.w) >= 0;
        if (!crossU && !crossV) return -1;
    }
    ivec3 cell = p.xyz + u + v;
    if (repoPoolSolidId(cell) != id) return -1;
    return nativeGiIndex(iChannel0, origin, width, cell, p.w);
}

vec4 nativeGiBakeTexel(ivec2 p, ivec2 origin, ivec2 available, int width, int phase) {
    int address = p.x + p.y * width;
    if (address == 0) {
        float blend = smoothstep(float(GI_SOURCE), float(GI_SETTLED), float(phase));
        return vec4(blend, 0, 0, phase >= GI_SOURCE ? float(NATIVE_GI_REVISION) : 0.0);
    }
    if (phase == 0 || phase > GI_SOURCE + 1) discard;
    if (phase == GI_SOURCE + 1) return texelFetch(iChannel0, origin + p, 0);
    if (address <= NATIVE_GI_DIRECTORY_TEXELS) {
        if (phase > GI_OCCLUSION) discard;
        return bakeGiDirectory(origin, width, address - 1, phase);
    }

    int index = address - 1 - NATIVE_GI_DIRECTORY_TEXELS;
    if (phase == 2 && index < GI_PREFIX_TEXELS) {
        int group = 4 * index;
        ivec4 counts = ivec4(0);
        for (int i = 0; i < 4; ++i) counts[i] = bakeGiPrefixBlock(origin, width, group + i);
        return vec4(counts);
    }
    if (phase < GI_OCCLUSION) discard;
    if (p.y < nativeGiHeaderHeight(width)) {
        if (index >= NATIVE_GI_AO_TEXELS) discard;
        if (phase > GI_SOURCE) discard;
        if (phase == GI_SOURCE) return texelFetch(iChannel0, origin + p, 0);
        uvec4 entries = uvec4(0u);
        for (int i = 0; i < 4; ++i) {
            int face = bakeGiFindFace(origin, width, 4 * index + i);
            if (face < 0) continue;
            ivec4 cell = bakeGiCell(face / 10, face % 10 + 2);
            entries[i] = (uint(face + 1) << 8u) |
                bakeGiOcclusion(cell.xyz, bakeGiNormal(cell.w), bakeGiU(cell.w), bakeGiV(cell.w));
        }
        return vec4(entries);
    }

    if (phase < GI_SOURCE) discard;
    ivec2 storage = nativeGiStorage(available);
    int patchY = p.y - nativeGiHeaderHeight(width);
    int fullHeight = nativeGiTileRows(storage.x, width);
    ivec2 delta = ivec2(0);
    int slot;
    if (patchY >= fullHeight) {
        slot = storage.x + (patchY - fullHeight) * width + p.x;
    } else {
        slot = patchY / 3 * (width / 3) + p.x / 3;
        delta = ivec2(p.x % 3, patchY % 3) - 1;
        if (slot >= storage.x) discard;
    }
    if (slot >= storage.x + storage.y) discard;
    int neighbor = delta == ivec2(0) ? slot : bakeGiPatchNeighbor(origin, width, slot, delta);
    return neighbor >= 0 && neighbor < storage.x + storage.y ? bakedGiLight(origin, width, neighbor) : vec4(0.0);
}

bool bakeStaticAtlases(ivec2 pixel, ivec2 size, ivec2 state, int phase, out vec4 color) {
    ivec2 giSize = giAtlasAvailable(size);
    ivec2 giOrigin = giAtlasOrigin(size);
    ivec2 local = pixel - giOrigin;
    int giWidth = nativeGiWidth(giSize);
    if (giWidth >= 3 && giSize.y >= nativeGiHeight(giSize) &&
        all(greaterThanEqual(local, ivec2(0))) && local.x < giWidth && local.y < nativeGiHeight(giSize)) {
        color = nativeGiBakeTexel(local, giOrigin, giSize, giWidth, phase);
        return true;
    }

    ivec3 ceramic = phase > 0 ? ivec3(texelFetch(iChannel0, state - ivec2(1, 0), 0).xyz) : repoCeramicAtlas(size);
    int levels = ceramic.z > 0 ? int(round(log2(float(ceramic.z)))) : 0;
    if (all(equal(pixel, state - ivec2(1, 0)))) {
        color = vec4(vec3(ceramic), float(min(levels, phase)));
        return true;
    }
    ivec3 mosaic = phase > 0 ? ivec3(texelFetch(iChannel0, state - ivec2(2, 0), 0).xyz) : repoMosaicAtlas(size, ceramic);
    int mosaicLevels = mosaic.z > 0 ? int(round(log2(float(mosaic.z)))) : 0;
    if (all(equal(pixel, state - ivec2(2, 0)))) {
        color = vec4(vec3(mosaic), float(min(mosaicLevels, phase)));
        return true;
    }
    ivec2 mosaicLocal = pixel - mosaic.xy;
    bool inMosaic = all(greaterThanEqual(mosaicLocal, ivec2(0))) && all(lessThan(mosaicLocal, mosaic.z * ivec2(3, 2) / 2));
    if (repoCeramicMipTexel(iChannel0, pixel, inMosaic ? mosaic : ceramic, phase, inMosaic, color)) return true;
    ivec2 photonAddress = state - ivec2(3, 0);
    if (all(equal(pixel, photonAddress))) {
        vec2 rows = phase > 0 ? texelFetch(iChannel0, photonAddress, 0).xz : vec2(
            float(shallowPhotonStart(size, ceramic, mosaic)), 0.0);
        if (phase == 0) rows.y = float(windowPhotonStart(size, ceramic, mosaic, int(rows.x)));
        color = vec4(rows.x, float(phase > 0), rows.y, 0.0);
        return true;
    }
    return false;
}

vec4 bakeCausticSpan(int sheet, int tile, int row) {
    ivec2 origin = waterAtlasOrigin(sheet, tile);
    int low = tile;
    int high = -1;
    int first = max(row - 1, 0);
    int last = min(row + 2, tile - 1);
    for (int x = 0; x < tile; ++x) {
        for (int y = first; y <= last; ++y) {
            if (texelFetch(iChannel0, origin + ivec2(x, y), 0).w > 0.0) {
                low = min(low, x);
                high = x;
                break;
            }
        }
    }
    float edge = sheet == 3 || sheet == 4 ? 6.64 : WATER_MAP_HALF_WIDTH;
    vec2 support = (vec2(low, high) + vec2(-1.5001, 0.5001)) *
        ((edge + WATER_MAP_HALF_WIDTH) / float(tile - 2)) - WATER_MAP_HALF_WIDTH;
    return vec4(support, 0.0, 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    const int atlasLayoutRevision = 7;
    const int staticAtlasReady = GI_PUBLISH + 6;
    ivec2 size = ivec2(iResolution.xy);
    ivec2 pixel = ivec2(fragCoord);
    ivec2 state = size - 1;
    vec3 revision = vec3(vec2(size), float(NATIVE_GI_REVISION * 256 + atlasLayoutRevision));
    vec4 previous = vec4(0.0);
    int phase = 0;
    if (iFrame > 0 && size.x > REPO_ATLAS_STATE.x) {
        previous = texelFetch(iChannel0, REPO_ATLAS_STATE, 0);
        if (all(equal(vec3(previous.xy, abs(previous.z)), revision)) &&
            previous.a >= 0.0 && previous.a <= float(staticAtlasReady)) {
            phase = min(staticAtlasReady, int(previous.a) + 1);
        }
    }
    if (all(equal(pixel, REPO_KEYBOARD_STATE))) {
        ivec2 keyboardSize = textureSize(iChannel1, 0);
        bool keyboardReady = keyboardSize.x == 256 && keyboardSize.y >= 3;
        fragColor = keyboardReady ? vec4(float(controlHeldKeys()), float(controlKey(82)), 0.0, 0.0) : vec4(0.0);
        return;
    }
    if (all(equal(pixel, REPO_ATLAS_STATE))) {
        bool hardwareLinear = phase > 0 && repoAtlasHasLinear(iChannel0, size);
        fragColor = vec4(revision.xy, hardwareLinear ? revision.z : -revision.z, float(phase));
        return;
    }
    ivec2 voxelOrigin = voxelAtlasOrigin(size);
    ivec2 voxel = pixel - voxelOrigin;
    if (all(greaterThanEqual(voxel, ivec2(0))) && all(lessThan(voxel, ivec2(64, 16)))) {
        if (!voxelAtlasFits(size, voxelOrigin)) discard;
        if (phase == 0) fragColor = buildVoxelAtlas(voxel);
        else if (phase == 1) fragColor = texelFetch(iChannel0, pixel, 0);
        else discard;
        return;
    }
    if (repoAdaptTexel(pixel, size, phase, iTimeDelta, false, fragColor)) return;
    int tile = waterAtlasTile(size);
    ivec2 waterPixel = pixel - ivec2(0, WATER_ATLAS_Y);
    ivec2 index = waterPixel / tile;
    int sheet = index.x + WATER_COLUMNS * index.y;
    bool waterTexel = tile >= 4 && waterPixel.y >= 0 && index.x < WATER_COLUMNS && sheet < WATER_SHEETS;
    bool windowPhoton = false;
    vec2 probe = waterTexel ? waterAtlasWorld(sheet, waterPixel - index * tile, tile) : vec2(0.0);
    if (!waterTexel) {
        ivec2 spans = causticSpanOrigin(size);
        if (tile >= 4 && pixel.y >= spans.y && pixel.x >= spans.x) {
            int span = (pixel.y - spans.y) * (size.x - spans.x) + pixel.x - spans.x;
            if (span < WATER_SHEETS * tile) {
                if (phase >= CAUSTIC_SPAN_READY + 2) discard;
                fragColor = phase >= CAUSTIC_SPAN_READY
                    ? bakeCausticSpan(span / tile, tile, span % tile) : vec4(0.0);
                return;
            }
        }
        if (phase < staticAtlasReady && bakeStaticAtlases(pixel, size, state, phase, fragColor)) return;
        if (phase == 0) discard;
        ivec2 photonRows = ivec2(texelFetch(iChannel0, state - ivec2(3, 0), 0).xz);
        int shallow = pixel.x + (pixel.y - photonRows.x) * size.x;
        if (photonRows.x < 0 || pixel.y < photonRows.x || shallow >= SHALLOW_COUNT) {
            int window = pixel.x + (pixel.y - photonRows.y) * size.x;
            if (photonRows.y < 16 || pixel.y < photonRows.y || window >= WINDOW_PHOTON_COUNT) discard;
            int z = WINDOW_PHOTON_FIRST_Z + window / WINDOW_PHOTON_HALF_X;
            int x = 2 * (window % WINDOW_PHOTON_HALF_X) + (z & 1) - WINDOW_PHOTON_HALF_X;
            probe = (vec2(x, z) + 0.5) * WINDOW_PHOTON_SPACING;
            windowPhoton = true;
        } else {
            int z = SHALLOW_FIRST_Z + shallow / SHALLOW_HALF_X;
            int x = 2 * (shallow % SHALLOW_HALF_X) + 1 - (z & 1) - SHALLOW_HALF_X;
            probe = (vec2(x, z) + 0.5) * SHALLOW_SPACING;
        }
    }

    vec2 illumination = phase > 1 ? texelFetch(iChannel0, pixel, 0).zw : vec2(0.0);
    if (phase == 1 && !windowPhoton) {
        vec3 origin = vec3(probe.x, 0.002, probe.y);
        bool water = !waterTexel || waterAt(iChannel0, origin - vec3(0.0, 0.004, 0.0));
        vec3 tint = water ? sunTransmittance(iChannel0, origin, SUN_DIRECTION) : vec3(0.0);
        uvec3 rgb = uvec3(roundEven(255.0 * tint));
        uint tintCode = all(equal(tint, vec3(1.0))) ? 0u : rgb.x | (rgb.y << 8u) | (rgb.z << 16u);
        illumination = vec2(float(tintCode), float(tint.g > 0.0 || tintCode != 0u));
        if (!waterTexel) illumination.x = float(tint.g > 0.0);
    }
    bool lit = waterTexel || (windowPhoton ? phase >= 2 &&
        repoAtlasSample(iChannel0, waterAtlasCoord(probe, tile), size, previous.z > 0.0).w > 0.0 : illumination.x != 0.0);
    if (!lit) {
        fragColor = vec4(0.0);
        return;
    }
    RepoWaterField waves = repoWaterField(galleryWorldXZ(probe), 0.0, iTime);
    if (waterTexel) fragColor = vec4(-waves.grad.x, waves.grad.y, illumination);
    else if (windowPhoton) fragColor = bakeWindowReflection(probe, waves, tile, sideCausticTile(size, tile));
    else fragColor = bakeShallowPhoton(probe, waves);
}
