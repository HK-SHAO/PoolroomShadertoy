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

Hit traceGiSolids(sampler2D atlas, Ray ray, float maxDistance) {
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
        uvec2 words = uvec2(texelFetch(atlas, offset + ivec2(worldXY.x + 16 * word, worldXY.y), 0).xy);
        uint bits = (words.x | (words.y << 16u)) & range;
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
                return Hit(max(hitT, 0.00001),vec3(-n.x,n.yz),SOLID,ivec3(worldXY,word * 32 + bit));
            }
        } else if (!parallel.z) {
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

Hit traceThroughGlass(sampler2D atlas, vec3 origin, vec3 direction, float reach, out vec3 throughput) {
    Ray ray = makeRay(origin, direction);
    throughput = vec3(1.0);
    float travelled = 0.0;
    for (int segment = 0; segment < 2; ++segment) {
        Hit hit = traceGiSolids(atlas, ray, reach - travelled);
        hit.t += travelled;
        if (hit.surface == SKY || segment > 0 || repoPoolGlassCell(hit.cell) == 0) return hit;
        vec3 entry = ray.origin + direction * (hit.t - travelled) - hit.normal * 0.00015;
        Ray inside = Ray(clampedSurfacePoint(entry, hit.normal, vec3(hit.cell), false), direction, ray.inv);
        RepoPoolGlassSpan span = repoTracePoolGlass(atlas, inside);
        vec3 exit = inside.origin + direction * span.distance + span.crossing * 0.00015;
        travelled = hit.t + span.distance;
        throughput = span.transmittance * (1.0 - repoFresnel(abs(dot(direction, hit.normal)), 1.0, POOL_GLASS_IOR))
                   * (1.0 - repoFresnel(abs(dot(direction, span.outward)), 1.0, POOL_GLASS_IOR));
        if (span.nextSurface == SOLID) {
            return Hit(travelled, -span.outward, SOLID, galleryCell(exit));
        }
        if (travelled >= reach) return Hit(FAR, vec3(0.0), SKY, ivec3(0));
        ray.origin = exit;
    }
    return Hit(FAR, vec3(0.0), SKY, ivec3(0));
}

vec4 bakeWindowReflection(vec2 source, RepoWaterField field, int tile, int side) {
    vec3 n = vec3(field.grad.x, 1.0, -field.grad.y);
    float invLength = inversesqrt(dot(n, n));
    n *= invLength;
    vec3 ray = reflect(-SUN_DIRECTION, n);
    if (!(ray.y > 0.02)) return vec4(0.0);
    vec3 origin = vec3(source.x, 0.002, source.y);
    Hit hit = traceGiSolids(iChannel0, makeRay(origin, ray), 12.0);
    if (hit.surface != SOLID || repoPoolSolidId(hit.cell) != POOL_WALL_ID) return vec4(0.0);
    vec3 point = origin + ray * hit.t;
    int slot;
    if (hit.normal.x < -0.5 && abs(point.x - 6.5) < 0.001) slot = 0;
    else if (hit.normal.y < -0.5 && abs(point.y - 5.0) < 0.001) slot = 1;
    else return vec4(0.0);
    ExtendedCausticPlane plane = EXTENDED_CAUSTIC_PLANES[0];
    if (slot == 1) plane = EXTENDED_CAUSTIC_PLANES[1];
    vec2 uv = slot == 0 ? point.zy : point.zx;
    if (!all(greaterThanEqual(uv, plane.low)) || !all(lessThanEqual(uv, plane.high))) return vec4(0.0);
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

ivec2 bakeGiCenterAddress(int width, ivec2 storage, int slot) {
    if (slot < storage.x) return nativeGiOrigin(width, slot) + 1;
    int index = slot - storage.x;
    return ivec2(index % width, nativeGiHeaderHeight(width) + nativeGiTileRows(storage.x, width) + index / width);
}

vec4 bakeGiCenter(ivec2 origin, int width, ivec2 storage, int slot) {
    if (slot < 0 || slot >= storage.x + storage.y) return vec4(0.0);
    return texelFetch(iChannel0, origin + bakeGiCenterAddress(width, storage, slot), 0);
}

vec3 bakeGiSky(vec3 direction) {
    float y = direction.y;
    return mix(vec3(0.0004, 0.0005, 0.0009), vec3(0.0047, 0.0061, 0.0088), smoothstep(-0.04, 0.06, y)) +
        exp(-8.0 * abs(y)) * vec3(0.007, 0.008, 0.010);
}

vec3 bakeGiUnderwaterSun(vec3 p, vec3 n) {
    vec3 direction = -refract(-SUN_DIRECTION, vec3(0, 1, 0), 1.0 / WATER_IOR);
    float cosine = max(0.0, dot(n, direction));
    if (cosine == 0.0) return vec3(0.0);
    float depth = -p.y / direction.y;
    vec2 surface = p.xz + direction.xz * depth;
    int tile = waterAtlasTile(textureSize(iChannel0, 0));
    if (tile < 4 || surface.y < START || surface.y >= START + float(WATER_SHEETS) * BAY) return vec3(0.0);
    vec2 solar = texelFetch(iChannel0, ivec2(waterAtlasCoord(surface, tile)), 0).zw;
    if (solar.y <= 0.0) return vec3(0.0);
    uint packed = uint(solar.x);
    vec3 tint = packed == 0u ? vec3(1.0) : (1.0 / 255.0) *
        vec3(uvec3(packed, packed >> 8u, packed >> 16u) & 255u);
    float fresnel = repoFresnel(SUN_DIRECTION.y, 1.0, WATER_IOR);
    return KEY_RADIANCE * tint * exp(-WATER_ABSORPTION * depth) * ((1.0 - fresnel) * cosine);
}

bool bakeGiExterior(ivec3 cell, ivec3 normal) {
    ivec3 adjacent = cell + normal;
    return any(lessThan(adjacent, ivec3(2, 0, 2))) || any(greaterThan(adjacent, ivec3(11, 9, 94)));
}

vec3 bakeGiDecodeSource(float packed) {
    uint bits = uint(packed);
    vec3 linear = vec3(uvec3(bits, bits >> 8u, bits >> 16u) & 255u) * (1.0 / 255.0);
    return 2.0 * linear * linear;
}

float bakeGiEncodeSource(vec3 light) {
    uvec3 code = uvec3(round(sqrt(clamp(0.5 * light, 0.0, 1.0)) * 255.0));
    return float(code.r | (code.g << 8u) | (code.b << 16u));
}

vec3 bakeGiAlbedo(int id) {
    if (id == POOL_MOSAIC_ID) return POOL_MOSAIC_BASE;
    if (repoPoolIsLight(id)) return POOL_LIGHT_ALBEDO[id - POOL_LIGHT_FIRST];
    return ADAPT_WALL;
}

ivec3 bakeGiU(int direction) {
    return direction < 2 ? ivec3(0, 1, 0) : ivec3(1, 0, 0);
}

ivec3 bakeGiV(int direction) {
    return direction < 4 ? ivec3(0, 0, 1) : ivec3(0, 1, 0);
}

vec3 bakeGiSun(vec3 center, vec3 normal, vec3 tangent, vec3 bitangent) {
    float cosine = max(0.0, dot(normal, SUN_DIRECTION));
    vec3 light = vec3(0.0);
    for (int sampleIndex = 0; sampleIndex < 16; ++sampleIndex) {
        vec2 offset = (vec2(sampleIndex & 3, (sampleIndex >> 2) & 3) + 0.5) * 0.25 - 0.5;
        vec3 p = center + (tangent * offset.x + bitangent * offset.y);
        if (p.y < 0.0 && waterAt(iChannel0, p)) {
            light += bakeGiUnderwaterSun(p, normal);
        } else if (cosine > 0.0) {
            light += sunTransmittance(iChannel0, p, SUN_DIRECTION) * (KEY_RADIANCE * cosine);
        }
    }
    return light / 16.0;
}

vec3 bakeGiExteriorLight(ivec3 n) {
    if (n.y > 0) return vec3(0.0048, 0.0062, 0.0090);
    if (n.y < 0) return vec3(0.0006, 0.0007, 0.0011);
    return vec3(0.0035, 0.0042, 0.0059);
}

const int GI_RAYS = 32;

vec3 bakeGiGather(ivec2 origin, int width, ivec2 storage, ivec4 cell, vec3 center,
    vec3 normal, vec3 tangent, vec3 bitangent, int iteration) {
    vec2 rotation = fract(float(iteration) * vec2(0.7548776662, 0.5698402910) +
        vec2(repoPcg3d(uvec3(cell.xyz) * 6u + uint(cell.w)).xy) * (1.0 / 4294967296.0));
    vec3 light = vec3(0.0);
    for (int sampleIndex = 0; sampleIndex < GI_RAYS; ++sampleIndex) {
        float i = float(sampleIndex) + 0.5;
        vec2 stratum = fract(vec2(i / float(GI_RAYS), i * 0.61803398875) + rotation);
        vec2 disk = sqrt(stratum.x) * vec2(cos(TAU * stratum.y), sin(TAU * stratum.y));
        vec2 offset = fract(i * vec2(0.7548776662, 0.5698402910) + rotation.yx) - 0.5;
        vec3 p = center + (tangent * offset.x + bitangent * offset.y);
        vec3 ray = normal * sqrt(max(0.0, 1.0 - dot(disk, disk))) + tangent * disk.x + bitangent * disk.y;
        vec3 throughput;
        Hit hit = traceThroughGlass(iChannel0, p, ray, FAR, throughput);
        float surface = abs(ray.y) > 1e-8 ? -p.y / ray.y : FAR;
        float end = min(hit.t, ray.y > 0.0 ? surface : FAR);
        float water = p.y < 0.0 ? end : ray.y < 0.0 ? max(0.0, end - surface) : 0.0;
        if (water != 0.0) throughput *= exp(-WATER_ABSORPTION * water);
        if (hit.surface == SKY) {
            light += throughput * bakeGiSky(ray);
        } else {
            int source = nativeGiIndex(iChannel0, origin, width, hit.cell,
                nativeGiDirection(vec3(-hit.normal.x, hit.normal.yz)));
            vec4 transport = bakeGiCenter(origin, width, storage, source);
            int id = repoPoolSolidId(hit.cell);
            light += throughput * (transport.a >= 1.0
                ? bakeGiDecodeSource(transport.a - 1.0) + bakeGiAlbedo(id) * transport.rgb
                : repoPoolEmission(id));
        }
    }
    return light / float(GI_RAYS);
}

vec4 bakeGiStep(ivec2 origin, int width, ivec2 storage, int slot, int phase) {
    int face = bakeGiFaceId(origin, width, slot);
    if (face < 0) return vec4(0.0);
    ivec4 cell = bakeGiCell(face / 10, face % 10 + 2);
    ivec3 n = bakeGiNormal(cell.w);
    bool exterior = bakeGiExterior(cell.xyz, n);
    int material = repoPoolSolidId(cell.xyz);
    vec3 albedo = bakeGiAlbedo(material);
    if (phase > GI_START + 1 && phase < GI_FINALIZE && exterior) discard;
    vec4 prior = bakeGiCenter(origin, width, storage, slot);
    if (phase == GI_FINALIZE) {
        return vec4(exterior ? bakeGiExteriorLight(n) : prior.rgb, 1.0);
    }
    ivec3 u = bakeGiU(cell.w);
    ivec3 v = bakeGiV(cell.w);
    vec3 center = galleryLocal(vec3(cell.xyz) + 0.5 + 0.502 * vec3(n));
    vec3 normal = vec3(-n.x, n.yz);
    vec3 tangent = vec3(-u.x, u.yz);
    vec3 bitangent = vec3(-v.x, v.yz);
    if (phase == GI_SOURCE) {
        vec3 sun = exterior ? vec3(0.0) : bakeGiSun(center, normal, tangent, bitangent);
        float source = bakeGiEncodeSource(repoPoolEmission(material) + albedo * sun);
        return vec4(vec3(0.0), source + 1.0);
    }
    if (exterior) return phase == GI_START ? vec4(bakeGiExteriorLight(n), prior.a) : prior;
    int iteration = phase - GI_START;
    vec3 light = bakeGiGather(origin, width, storage, cell, center, normal, tangent, bitangent, iteration);
    float weight = 1.0 / float(max(1, iteration - GI_BOUNCES + 2));
    return vec4(mix(prior.rgb, light, weight), prior.a);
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
        float blend = float(phase >= GI_PUBLISH);
        return vec4(blend, 0, 0, blend * float(NATIVE_GI_REVISION));
    }
    if (phase == 0 || phase > GI_PUBLISH + 1) discard;
    if (phase == GI_PUBLISH + 1) return texelFetch(iChannel0, origin + p, 0);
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
    if (phase == GI_PUBLISH) {
        int neighbor = delta == ivec2(0) ? slot : bakeGiPatchNeighbor(origin, width, slot, delta);
        return bakeGiCenter(origin, width, storage, neighbor);
    }
    if (delta != ivec2(0)) discard;
    return bakeGiStep(origin, width, storage, slot, phase);
}

bool bakeGiAtlas(ivec2 pixel, ivec2 size, int phase, out vec4 color) {
    ivec2 giSize = giAtlasAvailable(size);
    ivec2 giOrigin = giAtlasOrigin(size);
    ivec2 local = pixel - giOrigin;
    int giWidth = nativeGiWidth(giSize);
    if (giWidth >= 3 && giSize.y >= nativeGiHeight(giSize) &&
        all(greaterThanEqual(local, ivec2(0))) && local.x < giWidth && local.y < nativeGiHeight(giSize)) {
        color = nativeGiBakeTexel(local, giOrigin, giSize, giWidth, phase);
        return true;
    }

    return false;
}

bool bakeStaticAtlases(ivec2 pixel, ivec2 size, ivec2 state, int phase, out vec4 color) {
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
    const int atlasLayoutRevision = 9;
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
    const int fullRows = WATER_SHEETS / WATER_COLUMNS;
    const int lastRow = WATER_SHEETS % WATER_COLUMNS;
    bool waterTexel = tile >= 4 && waterPixel.y >= 0 &&
        (waterPixel.y < fullRows * tile ? waterPixel.x < WATER_COLUMNS * tile :
        waterPixel.y < (fullRows + 1) * tile && waterPixel.x < lastRow * tile);
    bool windowPhoton = false;
    vec2 probe;
    if (waterTexel) {
        ivec2 index = waterPixel / tile;
        int sheet = index.x + WATER_COLUMNS * index.y;
        probe = waterAtlasWorld(sheet, waterPixel - index * tile, tile);
    } else {
        ivec2 spans = causticSpanOrigin(size);
        if (phase < CAUSTIC_SPAN_READY + 2 && tile >= 4 && pixel.y >= spans.y && pixel.x >= spans.x) {
            int span = (pixel.y - spans.y) * (size.x - spans.x) + pixel.x - spans.x;
            if (span < WATER_SHEETS * tile) {
                fragColor = phase >= CAUSTIC_SPAN_READY
                    ? bakeCausticSpan(span / tile, tile, span % tile) : vec4(0.0);
                return;
            }
        }
        if (phase <= GI_PUBLISH + 1 && bakeGiAtlas(pixel, size, phase, fragColor)) return;
        if (phase <= 10 && bakeStaticAtlases(pixel, size, state, phase, fragColor)) return;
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
