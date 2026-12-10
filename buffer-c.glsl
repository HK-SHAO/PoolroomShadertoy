// SPDX-FileCopyrightText: 2026 HK-SHAO
// SPDX-License-Identifier: GPL-3.0-only

float repoCelestialDisk(float mu, float radius, float cone) {
    float aa = max(cone, 1e-6);
    float outer = (radius + aa) * (radius + aa);
    float delta = max(0.0, radius - aa);
    float inner = delta * delta;
    float normalization = 2.0 * radius * radius / (outer + inner);
    return (1.0 - smoothstep(inner, outer, max(0.0, 2.0 * (1.0 - mu)))) * normalization;
}

vec3 repoCoverSolarDisk(vec3 dir, float cone) {
    float disk = repoCelestialDisk(dot(SUN_WORLD_DIRECTION, dir), SUN_RADIUS, cone);
    float radius = sin(SUN_RADIUS);
    return KEY_RADIANCE * (disk / (radius * radius));
}

vec2 repoSkyCoordinates(vec3 direction) {
    float yaw = direction.x == 0.0 ? sign(direction.z) * 0.25 : atan(direction.z, direction.x) / TAU;
    float pitch = asin(clamp(direction.y, -1.0, 1.0));
    return vec2(fract(yaw), (pitch - SKY_PITCH_MIN) / SKY_PITCH_SPAN);
}

vec4 repoSkySample(vec2 uv, ivec2 extent, int row) {
    vec2 sampleAt = uv * vec2(extent) - 0.5;
    ivec2 p = ivec2(floor(sampleAt));
    int x = (p.x + extent.x) % extent.x;
    int right = (x + 1) % extent.x;
    ivec2 y = clamp(p.y + ivec2(0, 1), 0, extent.y - 1) + row;
    vec2 w = fract(sampleAt);
    vec4 a = mix(texelFetch(iChannel1, ivec2(x, y.x), 0), texelFetch(iChannel1, ivec2(right, y.x), 0), w.x);
    vec4 b = mix(texelFetch(iChannel1, ivec2(x, y.y), 0), texelFetch(iChannel1, ivec2(right, y.y), 0), w.x);
    return mix(a, b, w.y);
}

vec4 repoSkyCloud(vec2 uv) {
    ivec2 size = textureSize(iChannel1, 0);
    if (any(lessThanEqual(size, ivec2(0)))) return vec4(0.0);
    vec4 marker = texelFetch(iChannel1, REPO_ATLAS_STATE, 0);
    if (!all(equal(marker.xy, vec2(size)))) return vec4(0.0);
    int tile = waterAtlasTile(size);
    int row = skyAtlasRow(tile, sideCausticTile(size, tile));
    ivec2 preview = skyPreviewSize(size, row);
    int previewCount = preview.x * preview.y;
    ivec2 high = skyHighSize(size, row, preview);
    int capacity = previewCount + high.x * high.y;
    if (previewCount == 0 || !(marker.z >= float(previewCount) && marker.z <= float(capacity))) return vec4(0.0);
    int count = int(marker.z);
    float blend = 0.0;
    if (high.x > 0) {
        int ready = (count - previewCount) / high.x;
        blend = ready == high.y ? 1.0 : smoothstep(1.0, 5.0, float(ready) - uv.y * float(high.y));
    }
    bool low = blend == 0.0;
    vec4 cloud = repoSkySample(uv, low ? preview : high, row + (low ? 0 : preview.y));
    if (!low && blend < 1.0) cloud = mix(repoSkySample(uv, preview, row), cloud, blend);
    return cloud;
}

vec3 repoSkyObserver(vec3 eye) {
    return galleryWorld(eye) + vec3(0.0, 1800.0, 0.0);
}

vec3 repoSkyRadiance(vec3 direction, float spread, vec3 observer) {
    vec3 world = vec3(-direction.x, direction.yz);
    vec3 light = repoCoverAtmosRadiance(repoAtmosSkyPath(observer, world), world);
    vec3 disk = repoCoverSolarDisk(world, spread);
    if (world.y < sin(SKY_PITCH_MIN) - 0.002) return light + disk;
    float depth = repoAtmosSphere(observer, world, 3750.0).y;
    vec3 lookup = normalize(world + (observer - SKY_ATMOS_ORIGIN) / max(depth, 1.0));
    vec2 uv = repoSkyCoordinates(lookup);
    if (uv.y < 0.0 || uv.y >= SKY_CLOUD_FRACTION) return light + disk;
    uv.y /= SKY_CLOUD_FRACTION;
    vec4 cloud = repoSkyCloud(uv);
    cloud *= 1.0 - smoothstep(0.9, 1.0, uv.y);
    float transmission = 1.0 - cloud.a;
    return max(light + cloud.rgb, light * transmission) + disk * transmission;
}

vec3 normalToWorld(vec3 normal) {
    return vec3(-normal.x, normal.yz);
}

RepoMaterial ceramicMaterial(int id, vec3 p, vec3 n, vec2 halfTile) {
    if (id != POOL_WALL_ID && id != POOL_MOSAIC_ID) return repoPoolSpecialMaterial(id, n);
    vec3 worldPoint = galleryWorld(p);
    vec3 worldNormal = normalToWorld(n);
    if (id == POOL_MOSAIC_ID) {
        vec2 q = repoMaterialUv(worldPoint, worldNormal) * POOL_MOSAIC_SCALE;
        vec2 h = max(halfTile * (POOL_MOSAIC_SCALE / 4.0), vec2(1e-5));
        vec3 random = repoMosaicTileRandom(q, h);
        vec2 flipped = q * repoMosaicTileFlip(random);
        ivec2 size = textureSize(iChannel0, 0);
        float extent = texelFetch(iChannel0, size - ivec2(3, 1), 0).z;
        vec4 detail = extent >= 16.0 ? repoSampleCeramic(iChannel0, flipped, h, true)
            : repoMosaicDetail(fract(flipped), clamp(h, vec2(0.5 / 256.0), vec2(0.5)));
        RepoMaterial material = repoMosaicMaterial(q, h, worldNormal, random, detail);
        material.normal = normalToWorld(material.normal);
        return material;
    }
    vec2 q = 4.0 * repoMaterialUv(worldPoint, worldNormal);
    vec2 h = max(halfTile, vec2(1e-5));
    uvec3 seed = repoPcg3d(uvec3(uvec2(ivec2(floor(q))), 0x85ebca6bu));
    vec2 flip = mix(vec2(1.0), vec2(-1.0), lessThan(vec2(repoU01(seed.y), repoU01(seed.z)), vec2(0.5)));
    vec4 detail = repoSampleCeramic(iChannel0, q * flip, h, false);
    RepoMaterial material = repoCeramicMaterial(q, h, worldNormal, detail);
    material.normal = normalToWorld(material.normal);
    return material;
}

vec3 indirectLight(vec3 p, Hit hit, out float ao) {
    const int width = 384;
    ivec2 size = textureSize(iChannel0, 0);
    ivec2 offset = giAtlasOrigin(size);
    ivec2 available = size - offset - ivec2(0, ADAPT_ROWS);
    vec3 world = galleryWorld(p);
    vec3 normal = normalToWorld(hit.normal);
    vec3 light;
    if (available.x >= width && available.y >= nativeGiHeaderHeight(width) + nativeGiTileRows(NATIVE_GI_SLOTS, width)) {
        vec2 state = texelFetch(iChannel0, offset, 0).xw;
        if (state.y == float(NATIVE_GI_REVISION)) {
            int direction = nativeGiDirection(normal);
            int slot = nativeGiIndex(iChannel0, offset, width, hit.cell, direction);
            if (slot >= 0 && slot < NATIVE_GI_SLOTS) {
                vec2 axes = direction < 2 ? world.yz : (direction < 4 ? world.xz : world.xy);
                ao = nativeGiOcclusion(iChannel0, offset, width, slot, axes);
                vec2 q = fract(axes) + 0.5;
                vec2 f = fract(q);
                vec2 t = f * f * (3.0 - 2.0 * f);
                ivec2 p0 = offset + nativeGiOrigin(width, slot) + ivec2(q);
                vec4 sum = vec4(0.0);
                for (int i = 0; i < 4; ++i) {
                    ivec2 step = ivec2(i & 1, i >> 1);
                    vec4 tap = texelFetch(iChannel0, p0 + step, 0);
                    vec2 weight = mix(1.0 - t, t, vec2(step));
                    sum += vec4(tap.rgb, min(tap.a, 1.0)) * (weight.x * weight.y);
                }
                return mix(NATIVE_GI_PREVIEW, sum.rgb / max(sum.a, 0.0001), state.x);
            }
        }
    } else if (nativeGiSample(iChannel0, offset, giAtlasAvailable(size), world, normal, light, ao)) {
        return light;
    }
    ao = sourceAo(iChannel0, p, hit.normal);
    return NATIVE_GI_PREVIEW;
}

vec3 causticAt(vec2 xz) {
    ivec2 size = textureSize(iChannel1, 0);
    int tile = waterAtlasTile(size);
    if (tile < 4) return vec3(0.0);
    return repoAtlasSample(iChannel1, waterAtlasCoord(xz, tile), size, repoHardwareLinear).rgb;
}

vec3 projectedCaustic(vec3 p, vec3 n) {
    if (n.y > 0.5) {
        if (p.y < 0.0 && p.z >= START && (abs(p.y + 1.0) < 0.002 || abs(p.y + 3.0) < 0.002)) {
            return causticAt(p.xz);
        }
        return vec3(0.0);
    }
    int extra = extendedCausticPlane(p, n);
    int front = p.z >= CAUSTIC_SIDE_START ? frontCausticPlane(p, n) : -1;
    int plane = p.z >= CAUSTIC_SIDE_START ? causticPlaneIndex(p, n) : -1;
    if (extra < 0 && plane < 0 && front < 0) return vec3(0.0);
    ivec2 size = textureSize(iChannel1, 0);
    int waterTile = waterAtlasTile(size);
    if (waterTile < 4) return vec3(0.0);
    int tile = sideCausticTile(size, waterTile);
    if (tile < 4) return vec3(0.0);
    if (extra >= 0 && extendedCausticFits(size, tile, waterTile)) {
        vec3 light = repoAtlasSample(iChannel1, extendedCausticCoord(p, extra, tile, waterTile), size, repoHardwareLinear).rgb;
        if (plane < 0) return light;
        vec3 side = repoAtlasSample(iChannel1, sideCausticCoord(p, plane, tile, waterTile), size, repoHardwareLinear).rgb;
        return mix(light, side, smoothstep(CAUSTIC_SIDE_START, CAUSTIC_SIDE_START + 0.5, p.z));
    }
    if ((plane < 0 && front < 0) || (front >= 0 && !frontCausticFits(size, tile))) return vec3(0.0);
    vec2 at = front >= 0 ? frontCausticCoord(p, front, tile, waterTile) : sideCausticCoord(p, plane, tile, waterTile);
    return repoAtlasSample(iChannel1, at, size, repoHardwareLinear).rgb;
}

vec2 shadowRotation(vec2 fragCoord) {
    uvec2 pixel = uvec2(floor(vec2(fragCoord.x, iResolution.y - fragCoord.y)));
    uvec3 hash = repoPcg3d(uvec3(pixel.x ^ 0x68bc21ebu, pixel.y ^ 0x02e5be93u, 0x967a889bu));
    return vec2(repoU01(hash.x), repoU01(hash.y));
}

vec3 sampledSun(vec2 rotation, int phase) {
    vec2 sequence = fract(vec2(0.8566748838545029, 0.7338918566271261) *
        (float(phase & 0xffff) + 0.5) + vec2(0.19314718056, 0.41721356237) + rotation);
    float angle = TAU * sequence.y;
    return SUN_DIRECTION + (SUN_BITANGENT * cos(angle) + SUN_TANGENT * sin(angle)) *
        (SUN_RADIUS * sqrt(sequence.x));
}

bool inSpawnCorridor(vec3 p) {
    return all(greaterThan(p, vec3(3.5, 0.0, -50.0))) && all(lessThan(p, vec3(4.5, 2.0, -20.0)));
}

float stableSun(vec3 p) {
    if (inSpawnCorridor(p)) return 0.0;
    float shadow = facadeShadow(p, SUN_DIRECTION, 0.003, 0.011);
    return shadow >= 0.0 ? 1.0 - shadow : -1.0;
}

struct ShadowState {
    float mean;
    float count;
};

ShadowState sampleShadowHistory(vec2 p, uint tag) {
    ivec2 size = textureSize(iChannel2, 0);
    if (iFrame < 2 || !all(greaterThanEqual(p, vec2(0.5))) || !all(lessThan(p, vec2(size) - 0.5))) {
        return ShadowState(0.0, 0.0);
    }
    ivec2 base = ivec2(floor(p - 0.5));
    vec2 f = fract(p - 0.5);
    float mean = 0.0;
    float count = 0.0;
    float total = 0.0;
    for (int i = 0; i < 4; ++i) {
        ivec2 step = ivec2(i & 1, i >> 1);
        vec2 weight = mix(1.0 - f, f, vec2(step));
        float area = weight.x * weight.y;
        if (area <= 0.0) continue;
        uint data = historyData(texelFetch(iChannel2, base + step, 0).w);
        float seen = float((data >> 20u) & 127u);
        if (frameTag(data) != tag || seen < 0.5) continue;
        mean += float((data >> 12u) & 255u) * (area / 255.0);
        count += seen * area;
        total += area;
    }
    if (total < 0.35) return ShadowState(0.0, 0.0);
    return ShadowState(mean / total, round(clamp(count / total, 1.0, 127.0)));
}

struct PrimaryShadow {
    vec3 origin;
    vec2 historyPixel;
    uint tag;
    bool historyEnabled;
};

vec3 shadeSun(vec3 origin, vec2 coord, bool primary, PrimaryShadow receiver, out ShadowState history) {
    float stable = primary ? stableSun(receiver.origin) : -1.0;
    history = ShadowState(max(stable, 0.0), stable >= 0.0 ? 127.0 : 0.0);
    int count = 0;
    if (primary && stable < 0.0) {
        if (receiver.historyEnabled) history = sampleShadowHistory(receiver.historyPixel, receiver.tag);
        count = history.count < 0.5 ? 32 : history.count >= 48.0 ? 4 : 8;
    }
    bool fresh = count == 32;
    int phase = fresh ? 0 : (iFrame & 0xffff) * count;
    float tail = history.count + float(count) >= 127.0
        ? 1.0 - exp(-clamp(iTimeDelta, 0.0, 0.05) / 1.5) : 0.0;
    float sum = 0.0;
    vec2 range = vec2(1.0, 0.0);
    vec2 rotation = shadowRotation(coord);
    for (int i = 0; i <= count; ++i) {
        bool tint = i == count;
        if (tint && primary && (history.mean == 0.0 || !repoPoolWindowReach(origin))) break;
        vec3 transmission = sunTransmittance(iChannel0, tint ? origin : receiver.origin,
            sampledSun(rotation, tint ? iFrame : phase + i));
        if (!primary) return transmission;
        float visible = dot(transmission, vec3(1.0 / 3.0));
        if (tint) return visible > 0.0 ? transmission * (history.mean / visible) : vec3(history.mean);
        if (fresh) {
            sum += visible;
            range = vec2(min(range.x, visible), max(range.y, visible));
            if (i == 7 && range.x == range.y) {
                history = ShadowState(visible, 8.0);
                count = 8;
            } else if (i == count - 1) {
                history = ShadowState(sum / float(count), float(count));
            }
        } else {
            float rate = history.count < 127.0 ? 1.0 / (history.count + 1.0) : tail;
            history.mean += (visible - history.mean) * rate;
            history.count = min(history.count + 1.0, 127.0);
        }
    }
    return vec3(history.mean);
}

vec3 opaqueLight(int id, vec3 p, Hit hit, vec3 albedo, vec3 sunlight, out float ao) {
    vec3 indirect = indirectLight(p, hit, ao);
    vec3 direct = projectedCaustic(p, hit.normal) + sunlight * KEY_RADIANCE;
    return repoPoolEmission(id) + albedo * (indirect * ao + direct);
}

struct RepoOpticalRay {
    vec3 origin;
    vec3 direction;
    vec3 originDx;
    vec3 originDy;
    vec3 directionDx;
    vec3 directionDy;
};

struct RepoWaterRays {
    RepoOpticalRay reflected;
    RepoOpticalRay transmitted;
    float fresnel;
};

vec3 repoNeighborDirection(vec3 direction, vec3 delta) {
    vec3 neighbor = direction + delta;
    float norm = dot(neighbor, neighbor);
    return norm > 1e-10 && norm < 1e20 ? neighbor * inversesqrt(norm) : direction;
}

vec3 repoTransmittedNeighbor(vec3 rd, vec3 n, float eta) {
    vec3 direction = refract(rd, n, eta);
    if (dot(direction, direction) <= 1e-8) direction = rd - n * dot(rd, n);
    return dot(direction, direction) > 1e-8 ? normalize(direction) : rd;
}

RepoWaterRays repoWaterInterfaceRays(RepoOpticalRay ray, Hit hit, float cone, bool wet, float time, bool split) {
    float distance = hit.t;
    vec3 faceNormal = hit.normal;
    vec3 p = clampedSurfacePoint(ray.origin + ray.direction * distance, faceNormal, vec3(hit.cell), true);
    vec3 dx = repoPlaneDifferential(ray.direction, ray.directionDx, distance, faceNormal, ray.originDx);
    vec3 dy = repoPlaneDifferential(ray.direction, ray.directionDy, distance, faceNormal, ray.originDy);
    float footprint = max(cone, 0.5 * (length(dx) + length(dy)));
    vec3 n = faceNormal;
    vec3 nx0 = n;
    vec3 nx1 = n;
    vec3 ny0 = n;
    vec3 ny1 = n;
    if (faceNormal.y > 0.5) {
        RepoWaterField field = repoWaterField(galleryWorldXZ(p.xz), footprint, time);
        field.grad.x = -field.grad.x;
        field.curve.z = -field.curve.z;
        n = normalize(vec3(-field.grad.x, 1.0, -field.grad.y));
        mat2 hessian = mat2(field.curve.x, field.curve.z, field.curve.z, field.curve.y);
        vec2 dGradX = hessian * dx.xz * 0.5;
        vec2 dGradY = hessian * dy.xz * 0.5;
        vec2 gx0 = field.grad - dGradX;
        vec2 gx1 = field.grad + dGradX;
        vec2 gy0 = field.grad - dGradY;
        vec2 gy1 = field.grad + dGradY;
        nx0 = normalize(vec3(-gx0.x, 1.0, -gx0.y));
        nx1 = normalize(vec3(-gx1.x, 1.0, -gx1.y));
        ny0 = normalize(vec3(-gy0.x, 1.0, -gy0.y));
        ny1 = normalize(vec3(-gy1.x, 1.0, -gy1.y));
    }
    float side = wet ? -1.0 : 1.0;
    n *= side;
    nx0 *= side;
    nx1 *= side;
    ny0 *= side;
    ny1 *= side;
    vec3 incident = faceNormal * side;
    vec3 rx0 = repoNeighborDirection(ray.direction, -ray.directionDx * 0.5);
    vec3 rx1 = repoNeighborDirection(ray.direction, ray.directionDx * 0.5);
    vec3 ry0 = repoNeighborDirection(ray.direction, -ray.directionDy * 0.5);
    vec3 ry1 = repoNeighborDirection(ray.direction, ray.directionDy * 0.5);
    float etaI = wet ? WATER_IOR : 1.0;
    float etaT = wet ? 1.0 : WATER_IOR;
    float eta = etaI / etaT;
    float cosI = clamp(dot(-ray.direction, n), 0.0, 1.0);
    float sinT2 = eta * eta * (1.0 - cosI * cosI);
    float cosT = sqrt(max(0.0, 1.0 - sinT2));
    float fresnel = sinT2 < 1.0 ? repoFresnelCosines(cosI, cosT, etaI, etaT) : 1.0;
    bool transmit = 1.0 - fresnel > 0.0001;
    float eps = max(0.0001, distance * 1e-6);
    RepoOpticalRay reflectionRay = ray;
    if (split || !transmit) {
        reflectionRay = RepoOpticalRay(p + incident * eps, repoWaterReflect(ray.direction, n, incident), dx, dy,
            repoWaterReflect(rx1, nx1, incident) - repoWaterReflect(rx0, nx0, incident),
            repoWaterReflect(ry1, ny1, incident) - repoWaterReflect(ry0, ny0, incident));
    }
    if (!transmit) return RepoWaterRays(reflectionRay, reflectionRay, 1.0);
    vec3 outDir = eta * ray.direction + (eta * cosI - cosT) * n;
    float height = dot(outDir, incident);
    vec3 transmitted = normalize(outDir - incident * max(0.0, height + 0.0001));
    RepoOpticalRay transmissionRay = RepoOpticalRay(p - incident * eps, transmitted, dx, dy,
        repoTransmittedNeighbor(rx1, nx1, eta) - repoTransmittedNeighbor(rx0, nx0, eta),
        repoTransmittedNeighbor(ry1, ny1, eta) - repoTransmittedNeighbor(ry0, ny0, eta));
    return RepoWaterRays(reflectionRay, transmissionRay, fresnel);
}

float repoSpecularOcclusion(float ao, float nv, float roughness) {
    return clamp(pow(max(nv, 0.0) + ao, exp2(-16.0 * roughness - 1.0)) - 1.0 + ao, 0.0, 1.0);
}

mat3 repoTbn(vec3 n) {
    float s = n.z >= 0.0 ? 1.0 : -1.0;
    float a = -1.0 / (s + n.z);
    float b = n.x * n.y * a;
    return mat3(vec3(1.0 + s * n.x * n.x * a, s * b, -s * n.x), vec3(b, s + n.y * n.y * a, -n.y), n);
}

vec2 repoReflectionXi(vec2 frag, uint sampleIndex, uint seed) {
    uvec2 pixel = uvec2(max(floor(frag), vec2(0.0)));
    uvec3 hash = repoPcg3d(uvec3(pixel.x ^ 0x7f4a7c15u, pixel.y ^ 0x9e3779b9u, 0x243f6a88u ^ seed));
    vec2 phase = vec2(0.7548776662466927, 0.5698402909980532) * float(sampleIndex & 4095u);
    return fract(vec2(repoU01(hash.x), repoU01(hash.y)) + phase);
}

vec3 repoSampleGGX(vec3 v, float alpha, vec2 xi) {
    vec3 vh = normalize(vec3(alpha * v.xy, v.z));
    float z = 1.0 - xi.x * (1.0 + vh.z);
    float r = sqrt(max(0.0, 1.0 - z * z));
    float phi = TAU * xi.y;
    vec3 nh = vh + vec3(r * cos(phi), r * sin(phi), z);
    vec3 vout = vec3(alpha * nh.xy, max(0.0, nh.z));
    float norm = dot(vout, vout);
    return norm > 0.0 ? vout * inversesqrt(max(norm, 1e-30)) : vec3(0, 0, 1);
}

struct RepoReflection {
    vec3 direction;
    float weight;
};

RepoReflection repoTileReflection(vec3 rd, vec3 n, float roughness, vec2 frag, uint sampleIndex, float spread, float incidentIor, uint seed) {
    vec3 mirror = reflect(rd, n);
    float pixelSpread = max(spread, 1e-6);
    float sqrRough = roughness * roughness;
    float alpha = sqrRough * smoothstep(0.22, 0.32, roughness) * smoothstep(4.0 * pixelSpread, 12.0 * pixelSpread, sqrRough);
    float ndv = max(0.0, dot(n, -rd));
    float a2 = alpha * alpha;
    float smith = ndv > 0.0 ? 2.0 * ndv / (ndv + sqrt(a2 + (1.0 - a2) * ndv * ndv)) : 0.0;
    float w = repoFresnel(ndv, incidentIor, 1.5) * smith;
    if (alpha <= 0.0) return RepoReflection(mirror, w);
    mat3 basis = repoTbn(normalToWorld(n));
    vec3 worldView = normalToWorld(-rd);
    vec3 v = vec3(dot(worldView, basis[0]), dot(worldView, basis[1]), max(1e-5, ndv));
    vec3 halfVector = normalToWorld(normalize(basis * repoSampleGGX(v, alpha, repoReflectionXi(frag, sampleIndex, seed))));
    vec3 reflected = reflect(rd, halfVector);
    return RepoReflection(dot(reflected, n) > 0.0 ? normalize(reflected) : mirror, w);
}

float raySpread(RepoOpticalRay ray) {
    return 0.5 * (length(ray.directionDx) + length(ray.directionDy));
}

vec2 materialHalfTile(vec3 dx, vec3 dy, vec3 n) {
    return 2.0 * (abs(repoMaterialUv(dx, n)) + abs(repoMaterialUv(dy, n)));
}

vec2 opticalHalfTile(RepoOpticalRay ray, Hit hit) {
    vec3 dx = repoPlaneDifferential(ray.direction, ray.directionDx, hit.t, hit.normal, ray.originDx);
    vec3 dy = repoPlaneDifferential(ray.direction, ray.directionDy, hit.t, hit.normal, ray.originDy);
    return materialHalfTile(dx, dy, hit.normal);
}

Hit traceViewColumns(Ray ray, bool wet, bool primary) {
    const vec3 lower = vec3(-POOL_EDGE, -1.0, float(POOL_WATER_FIRST_Z - VOXEL_GRID_OFFSET.z));
    const vec3 upper = vec3(POOL_EDGE, 0.0, float(POOL_WATER_END_Z - VOXEL_GRID_OFFSET.z));
    if (wet && all(greaterThan(ray.origin, lower)) && all(lessThan(ray.origin, upper))) {
        bvec3 positive = greaterThan(ray.direction, vec3(0.0));
        vec3 target = mix(lower, upper, positive);
        vec3 times = mix((target - ray.origin) * ray.inv, vec3(FAR), equal(ray.direction, vec3(0.0)));
        bool crossX = times.x < min(times.y, times.z);
        bool crossY = !crossX && times.y < times.z;
        bvec3 crossed = bvec3(crossX, crossY, !crossX && !crossY);
        float distance = min(times.x, min(times.y, times.z));
        vec3 p = ray.origin + distance * ray.direction;
        const float bayStart = float(POOL_BAY_SOUTH + 1 - VOXEL_GRID_OFFSET.z);
        const float bayEnd = float(POOL_BAY_NORTH - VOXEL_GRID_OFFSET.z);
        const float deepStart = float(POOL_DEEP_FIRST_Z - VOXEL_GRID_OFFSET.z);
        bool adjoiningWater = (crossX && positive.x && p.z > bayStart && p.z < bayEnd) ||
            (crossY && !positive.y && p.z > deepStart);
        vec3 grid = galleryGrid(p);
        vec3 plane = round(grid);
        vec3 toEdge = mix(abs(grid - plane), vec3(1.0), crossed);
        if (!adjoiningWater && distance >= 0.00001 && distance < FAR &&
            all(greaterThan(toEdge, vec3(0.0001)))) {
            vec3 outward = vec3(crossed) * mix(vec3(-1.0), vec3(1.0), positive);
            ivec3 worldStep = ivec3(outward * vec3(-1.0, 1.0, 1.0));
            ivec3 cell = ivec3(mix(floor(grid), plane, crossed)) + VOXEL_GRID_OFFSET + min(ivec3(0), worldStep);
            ivec2 atlas = voxelAtlasOrigin(textureSize(iChannel0, 0));
            if (opaqueAt(iChannel0, atlas, cell)) return Hit(distance, -outward, SOLID, cell);
            return Hit(distance, outward, WATER, cell - worldStep);
        }
    }
    return traceColumns(iChannel0, ray, true, wet, FAR, primary);
}

float surfaceEpsilon(float distance) {
    return max(0.0015, abs(distance) * 0.00003);
}

float reflectionCone(float roughness, float spread) {
    float rough2 = roughness * roughness;
    float pixel = max(spread, 1e-6);
    return rough2 * smoothstep(4.0 * pixel, 12.0 * pixel, rough2);
}

vec3 opticalAlbedo(int id, vec3 p, vec3 n, vec2 halfTile) {
    if (repoPoolIsLight(id)) return POOL_LIGHT_ALBEDO[id - POOL_LIGHT_FIRST];
    vec3 worldNormal = normalToWorld(n);
    vec2 uv = repoMaterialUv(galleryWorld(p), worldNormal);
    if (id == POOL_WALL_ID) {
        return repoCeramicMaterial(4.0 * uv, halfTile, worldNormal, vec4(0.0)).albedo;
    }
    if (id == POOL_MOSAIC_ID) {
        vec2 q = uv * POOL_MOSAIC_SCALE;
        vec2 h = halfTile * (POOL_MOSAIC_SCALE / 4.0);
        return repoMosaicMaterial(q, h, worldNormal, repoMosaicTileRandom(q, h), vec4(0.0)).albedo;
    }
    return vec3(0.0);
}

RepoOpticalRay planeOpticRay(RepoOpticalRay ray, float t, vec3 normal, float eta) {
    vec3 point = ray.origin + ray.direction * t;
    vec3 dx = repoPlaneDifferential(ray.direction, ray.directionDx, t, normal, ray.originDx);
    vec3 dy = repoPlaneDifferential(ray.direction, ray.directionDy, t, normal, ray.originDy);
    vec3 direction = refract(ray.direction, normal, eta);
    if (dot(direction, direction) < 1e-9) {
        return RepoOpticalRay(point + normal * 0.0002, reflect(ray.direction, normal), dx, dy,
            reflect(ray.directionDx, normal), reflect(ray.directionDy, normal));
    }
    vec3 x0 = repoTransmittedNeighbor(repoNeighborDirection(ray.direction, -ray.directionDx * 0.5), normal, eta);
    vec3 x1 = repoTransmittedNeighbor(repoNeighborDirection(ray.direction, ray.directionDx * 0.5), normal, eta);
    vec3 y0 = repoTransmittedNeighbor(repoNeighborDirection(ray.direction, -ray.directionDy * 0.5), normal, eta);
    vec3 y1 = repoTransmittedNeighbor(repoNeighborDirection(ray.direction, ray.directionDy * 0.5), normal, eta);
    return RepoOpticalRay(point - normal * 0.0002, normalize(direction), dx, dy, x1 - x0, y1 - y0);
}

struct GlassTransmission {
    RepoOpticalRay ray;
    vec3 energy;
    float distance;
    float fresnel;
    bool wet;
};

GlassTransmission transmitGlass(RepoOpticalRay incident, Hit hit, bool wet) {
    float ior = wet ? WATER_IOR : 1.0;
    float front = repoFresnel(max(0.0, dot(-incident.direction, hit.normal)), ior, POOL_GLASS_IOR);
    RepoOpticalRay ray = planeOpticRay(incident, hit.t, hit.normal, ior / POOL_GLASS_IOR);
    ray.origin = clampedSurfacePoint(ray.origin, hit.normal, vec3(hit.cell), false);
    vec3 energy = vec3(1.0 - front);
    float distance = 0.0;

    for (int i = 0; i < 4; ++i) {
        RepoPoolGlassSpan span = repoTracePoolGlass(iChannel0, makeRay(ray.origin, ray.direction));
        energy *= span.transmittance;
        distance += span.distance;
        bool targetWet = span.nextSurface == WATER;
        float target = targetWet ? WATER_IOR : 1.0;
        float fresnel = repoFresnel(clamp(dot(ray.direction, span.outward), 0.0, 1.0), POOL_GLASS_IOR, target);
        ray = planeOpticRay(ray, span.distance, -span.outward, POOL_GLASS_IOR / target);
        bool exiting = fresnel <= 0.9999;
        ray.origin += (span.crossing - span.outward) * (exiting ? 0.0002 : -0.0002);
        if (exiting) {
            energy *= 1.0 - fresnel;
            return GlassTransmission(ray, energy, distance, front, targetWet);
        }
    }
    return GlassTransmission(ray, vec3(0.0), distance, front, false);
}

vec3 reflectDifferential(vec3 rd, vec3 dr, vec3 n, vec3 dn) {
    return reflect(dr, n) - 2.0 * (n * dot(rd, dn) + dn * dot(rd, n));
}

const int PATH_PRIMARY = 0;
const int PATH_SPECULAR = 1;
const int PATH_MEDIUM = 2;
const int MEDIUM_STEPS = 8;

vec3 traceView(RepoOpticalRay ray, Hit hit, vec3 point, bool wet, RepoMaterial material, int id,
               vec3 dx, vec3 dy, vec3 normalDx, vec3 normalDy, float spread, vec3 observer,
               PrimaryShadow receiver, vec2 coord, out ShadowState shadow, out vec3 anchor,
               out bool reflective, out vec3 diffuseFallback) {
    RepoOpticalRay view = ray;
    ivec2 voxelOffset = voxelAtlasOrigin(textureSize(iChannel0, 0));
    vec3 color = vec3(0.0);
    vec3 weight = vec3(1.0);
    int kind = PATH_PRIMARY;
    int steps = 0;
    vec2 branch = vec2(1.0, 0.0);
    vec2 travel = vec2(0.0);
    float roughness = 0.0;
    float cone = 0.0;
    bool pending = false;
    RepoOpticalRay pendingRay = ray;
    vec3 pendingWeight = vec3(0.0);
    bool pendingWet = false;
    vec3 split = vec3(0.0);
    vec3 splitDirection = ray.direction;
    bool splitBoth = false;
    anchor = point;
    reflective = false;
    diffuseFallback = vec3(0.0);
    shadow = ShadowState(0.0, 0.0);

    for (int i = 0; i < 2 + 2 * MEDIUM_STEPS; ++i) {
        bool medium = kind == PATH_MEDIUM;
        if (i > 0) hit = traceViewColumns(makeRay(ray.origin, ray.direction), wet, false);
        int surfaceId = i == 0 ? id : (hit.surface == SOLID ? repoPoolSolidId(hit.cell) : 0);
        if (wet) weight = repoAbsorb(weight, hit.t);
        if (medium) travel += branch * (hit.surface == SKY ? 256.0 : hit.t);
        bool ended = true;

        if (hit.surface == SKY) {
            float width = kind == PATH_PRIMARY ? VIEW_SCALE / iResolution.y
                : kind == PATH_SPECULAR ? cone : raySpread(ray);
            color += weight * repoSkyRadiance(ray.direction, width, observer);
        } else if (hit.surface == WATER || repoPoolIsGlass(surfaceId)) {
            bool water = hit.surface == WATER;
            RepoOpticalRay reflected;
            RepoOpticalRay transmitted;
            vec3 transmittance;
            float reflectance;
            bool throughWet;
            if (water) {
                float width = kind == PATH_SPECULAR ? hit.t * reflectionCone(roughness, raySpread(ray)) : 0.0;
                RepoWaterRays next = repoWaterInterfaceRays(ray, hit, width, wet, iTime, !medium);
                reflected = next.reflected;
                transmitted = next.transmitted;
                reflectance = next.fresnel;
                transmittance = vec3(1.0 - next.fresnel);
                throughWet = !wet;
            } else {
                GlassTransmission through = transmitGlass(ray, hit, wet);
                vec3 at = clampedSurfacePoint(ray.origin + ray.direction * hit.t, hit.normal, vec3(hit.cell), true);
                reflected = RepoOpticalRay(at + hit.normal * 0.0002, reflect(ray.direction, hit.normal),
                    repoPlaneDifferential(ray.direction, ray.directionDx, hit.t, hit.normal, ray.originDx),
                    repoPlaneDifferential(ray.direction, ray.directionDy, hit.t, hit.normal, ray.originDy),
                    reflect(ray.directionDx, hit.normal), reflect(ray.directionDy, hit.normal));
                transmitted = through.ray;
                reflectance = through.fresnel;
                transmittance = through.energy;
                throughWet = through.wet;
                if (medium) travel += branch * through.distance;
            }
            if (medium) {
                if (water && transmittance.x <= 0.0001) {
                    ray = reflected;
                } else {
                    weight *= transmittance;
                    ray = transmitted;
                    wet = throughWet;
                }
            } else {
                bool both = any(greaterThan(transmittance, vec3(0.0001)));
                if (both) {
                    pending = true;
                    pendingRay = transmitted;
                    pendingWeight = weight * transmittance;
                    pendingWet = throughWet;
                }
                if (kind == PATH_PRIMARY && water) {
                    split = vec3(hit.t, reflectance, float(wet));
                    splitDirection = reflected.direction;
                    splitBoth = both;
                }
                weight *= both || !water ? reflectance : 1.0;
                ray = reflected;
                kind = PATH_MEDIUM;
            }
            ended = all(lessThanEqual(weight, vec3(0.0)));
        } else {
            vec3 p = point;
            vec3 albedo = material.albedo;
            vec3 normal = material.normal;
            ivec3 face = hit.cell + ivec3(normalToWorld(hit.normal));
            bool submerged = wet;
            float offset = surfaceEpsilon(hit.t);
            if (kind != PATH_PRIMARY) {
                p = clampedSurfacePoint(ray.origin + ray.direction * hit.t, hit.normal, vec3(hit.cell), true);
                float width = kind == PATH_SPECULAR ? hit.t * cone : 0.0;
                albedo = opticalAlbedo(surfaceId, p, hit.normal, max(opticalHalfTile(ray, hit), vec2(4.0 * width)));
                normal = hit.normal;
                submerged = voxelWater(iChannel0, voxelOffset, face);
                offset = 0.004;
            }
            float ndl = submerged ? 0.0 : max(0.0, dot(normal, SUN_DIRECTION));
            vec3 sunlight = vec3(0.0);
            if (ndl > 0.0) {
                bool primary = kind == PATH_PRIMARY;
                ShadowState sampleState;
                sunlight = ndl * shadeSun(p + hit.normal * offset, coord, primary, receiver, sampleState);
                if (primary) shadow = sampleState;
            }
            float ao;
            vec3 diffuse = opaqueLight(surfaceId, p, hit, albedo, sunlight, ao);
            if (kind == PATH_PRIMARY) diffuseFallback = weight * diffuse;
            if (kind == PATH_PRIMARY && hit.t * spread < 2.0 && material.specular > 0.0) {
                float lod = smoothstep(0.5, 2.0, hit.t * spread);
                RepoReflection mirror = repoTileReflection(ray.direction, normal, material.roughness,
                    vec2(coord.x, iResolution.y - coord.y), uint(iFrame), spread, wet ? WATER_IOR : 1.0, 0u);
                float fresnel = material.specular * mirror.weight * (1.0 - lod) *
                    repoSpecularOcclusion(ao, max(0.0, dot(-ray.direction, normal)), material.roughness);
                if (fresnel > 0.0001) {
                    reflective = true;
                    color += weight * (1.0 - fresnel) * diffuse;
                    weight *= fresnel;
                    roughness = material.roughness;
                    cone = reflectionCone(roughness, spread);
                    vec3 origin = point + hit.normal * surfaceEpsilon(hit.t);
                    vec3 direction = dot(mirror.direction, hit.normal) > 0.001
                        ? mirror.direction : reflect(ray.direction, hit.normal);
                    ray = RepoOpticalRay(origin, direction, dx, dy,
                        reflectDifferential(ray.direction, ray.directionDx, normal, normalDx),
                        reflectDifferential(ray.direction, ray.directionDy, normal, normalDy));
                    wet = voxelWater(iChannel0, voxelOffset, face);
                    kind = PATH_SPECULAR;
                    ended = false;
                }
            }
            if (ended) color += weight * diffuse;
        }

        if (medium && !ended && ++steps == MEDIUM_STEPS) ended = true;
        if (!ended) continue;
        if (!pending) break;
        pending = false;
        ray = pendingRay;
        weight = pendingWeight;
        wet = pendingWet;
        steps = 0;
        branch = vec2(0.0, 1.0);
    }

    if (split.x > 0.0) {
        float apparent = split.x + travel.x;
        if (splitBoth) {
            float eta = split.z > 0.5 ? WATER_IOR : 1.0 / WATER_IOR;
            float cosI2 = clamp(0.5 * (1.0 - dot(view.direction, splitDirection)), 0.0, 1.0);
            float cosT2 = max(0.0, 1.0 - eta * eta * (1.0 - cosI2));
            float tInverse = cosT2 / max(split.x * cosT2 + travel.y * eta * cosI2, 1e-8);
            apparent = 1.0 / max(mix(tInverse, 1.0 / apparent, split.y), 1e-8);
        }
        anchor = view.origin + view.direction * apparent;
    }
    return color;
}

vec3 temporalColor(vec3 color) {
    float y = dot(color, vec3(0.25, 0.5, 0.25));
    return vec3(y, 0.5 * (color.r - color.b), 0.25 * (-color.r + 2.0 * color.g - color.b)) / (1.0 + y);
}

vec3 temporalRadiance(vec3 compressed) {
    float y = compressed.x;
    return max(vec3(y + compressed.y - compressed.z, y + compressed.z, y - compressed.y - compressed.z) /
        max(1.0 - y, 1e-5), vec3(0.0));
}

bool validRadiance(vec3 color) {
    return all(greaterThanEqual(color, vec3(0.0))) && all(lessThanEqual(color, vec3(65504.0)));
}

bool finiteRadiance(vec3 color) {
    return all(lessThan(floatBitsToUint(abs(color)), uvec3(0x7f800000u)));
}

bool historyMatches(vec4 sampleValue, uint tag) {
    return frameTag(historyData(sampleValue.w)) == tag && validRadiance(sampleValue.rgb);
}

vec4 historyColor(vec2 position, ivec2 size, uint tag, bool packed) {
    vec2 q = position - 0.5;
    int row = int(floor(q.y));
    float fy = fract(q.y);
    float firstX = packed ? (q.x - float(row & 1)) * 0.5 : q.x;
    if (fy < 1e-5 && fract(firstX) < 1e-5 && firstX >= 0.0) {
        vec4 value = texelFetch(iChannel2, ivec2(int(firstX), row), 0);
        return historyMatches(value, tag) ? vec4(value.rgb, 1.0) : vec4(0.0);
    }
    vec4 sum = vec4(0.0);
    for (int y = 0; y < 2; ++y) {
        int r = min(row + y, size.y - 1);
        int last = size.x - 1;
        float x = q.x;
        if (packed) {
            int offset = r & 1;
            last = (last - offset) / 2;
            x = clamp((x - float(offset)) * 0.5, 0.0, float(last));
        }
        int lo = int(x);
        float fx = fract(x);
        float wy = y == 0 ? 1.0 - fy : fy;
        vec4 a = texelFetch(iChannel2, ivec2(lo, r), 0);
        vec4 b = texelFetch(iChannel2, ivec2(min(lo + 1, last), r), 0);
        if (historyMatches(a, tag)) sum += vec4(a.rgb, 1.0) * ((1.0 - fx) * wy);
        if (historyMatches(b, tag)) sum += vec4(b.rgb, 1.0) * (fx * wy);
    }
    return vec4(sum.rgb / max(sum.w, 1e-5), sum.w);
}

vec3 resolveTemporal(vec3 color, vec2 pixel, vec2 screen, vec2 velocity, ivec2 size, Hit hit, uint tag,
                     bool valid, bool glossy, bool glass, bool moved, bool settling, bool packed) {
    vec3 center = temporalColor(color);
    vec2 signs = 1.0 - 2.0 * vec2(ivec2(pixel) & 1);
    vec3 sideX = dFdx(center) * signs.x;
    vec3 sideY = dFdy(center) * signs.y;
    float centerTag = float(tag);
    float tagX = dFdx(centerTag) * signs.x;
    float tagY = dFdy(centerTag) * signs.y;
    bool water = hit.surface == WATER;
    bool edge = tagX != 0.0 || tagY != 0.0;

    vec2 position = screen + velocity;
    if (settling || !valid || iFrame < 2 ||
        !all(greaterThanEqual(position, vec2(0.5))) || !all(lessThanEqual(position, vec2(size) - 0.5))) return color;
    vec4 old = historyColor(position, size, tag, packed);
    if (old.w <= 0.0 || all(equal(old.rgb, color))) return color;

    vec3 a = tagX == 0.0 ? center + sideX : center;
    vec3 b = tagY == 0.0 ? center + sideY : center;
    vec3 lo = min(center, min(a, b));
    vec3 hi = max(center, max(a, b));
    bool sameSurface = !moved && !glass && !water && !edge;
    float padScale = water ? 0.32 : (sameSurface ? 0.90 : 0.25);
    float padFloor = water ? 0.0015 : (sameSurface ? 0.0032 : 0.00065);
    vec3 pad = max((hi - lo) * padScale, vec3(padFloor));
    if (!edge) pad += 0.25 * min(abs(sideX), abs(sideY));
    vec3 offset = temporalColor(old.rgb) - (lo + hi) * 0.5;
    vec3 extent = (hi - lo) * 0.5 + pad;
    vec3 ratio = abs(offset) / extent;
    vec3 history = temporalRadiance((lo + hi) * 0.5 + offset / max(1.0, max(ratio.x, max(ratio.y, ratio.z))));

    float speed = length(velocity);
    float blend = edge ? 0.05 : mix(glossy ? 0.045 : 0.04, 0.12, smoothstep(0.5, 4.0, speed));
    if (sameSurface) blend *= 0.80;
    if (water) {
        blend = mix(0.07, 0.15, smoothstep(0.25, 2.2, speed));
        float change = length(color - history) / max(length(color) + length(history), 0.01);
        blend = max(blend, 0.35 * smoothstep(0.08, 0.35, change));
    }
    if (packed && moved) blend = max(blend, 0.23);
    return mix(history, color, mix(1.0, blend, old.w));
}

void mainImage(out vec4 fragColor, in vec2 storageCoord) {
    vec4 atlasState = texelFetch(iChannel0, REPO_ATLAS_STATE, 0);
    repoHardwareLinear = atlasState.z > 0.0;
    ViewPose view = loadView(iChannel1, 0);
    ivec2 size = ivec2(iResolution.xy);
    bool wet = waterAt(iChannel0, view.position);
    bool packed = wet && repoCheckerboardFits(size);
    vec2 fragCoord = storageCoord;
    if (packed) {
        int width = (repoCheckerboardWidth(size.x) + 1) & ~1;
        if (storageCoord.x >= float(width)) {
            if (all(equal(ivec2(storageCoord), size - 1))) {
                fragColor = vec4(vec2(size), 0.0, -1.0);
                return;
            }
            discard;
        }
        fragCoord.x = repoCheckerboardScreenX(ivec2(storageCoord), size.x);
    }
    ivec2 historySize = textureSize(iChannel2, 0);
    bool validMotion = texelFetch(iChannel1, ivec2(5, 0), 0).w > 0.5 &&
        all(equal(historySize, size)) && packed == repoCheckerboardActive(iChannel2, historySize);
    float pixel = VIEW_SCALE / iResolution.y;
    vec3 v = vec3((fragCoord + pixelJitter(iFrame) - iResolution.xy * 0.5) * pixel, 1.0);
    vec3 rd = normalize(view.basis * v);
    vec3 rayDx = dFdx(rd);
    vec3 rayDy = dFdy(rd);
    if (packed) {
        float footprint = pixel * inversesqrt(dot(v, v));
        rayDx = footprint * (view.basis[0] - rd * dot(rd, view.basis[0]));
        rayDy = footprint * (view.basis[1] - rd * dot(rd, view.basis[1]));
    }
    RepoOpticalRay ray = RepoOpticalRay(view.position, rd, vec3(0.0), vec3(0.0), rayDx, rayDy);
    Hit hit = traceViewColumns(makeRay(ray.origin, ray.direction), wet, true);
    vec3 point = view.position + hit.t * rd;
    vec3 dx = vec3(0.0);
    vec3 dy = vec3(0.0);
    float spread = 0.0;
    int id = 0;
    bool glass = false;
    RepoMaterial material = RepoMaterial(vec3(0.0), 1.0, hit.normal, 0.0);
    if (hit.surface == SOLID) {
        id = repoPoolSolidId(hit.cell);
        glass = repoPoolIsGlass(id);
        point = clampedSurfacePoint(point, hit.normal, vec3(hit.cell), true);
        dx = repoPlaneDifferential(rd, ray.directionDx, hit.t, hit.normal, vec3(0.0));
        dy = repoPlaneDifferential(rd, ray.directionDy, hit.t, hit.normal, vec3(0.0));
        spread = raySpread(ray);
        vec2 width = max(materialHalfTile(dx, dy, hit.normal), vec2(4.0 * hit.t * spread));
        material = ceramicMaterial(id, point, hit.normal, width);
    }

    float tag = surfaceTag(hit, point, wet);
    int surfaceId = hit.surface == WATER ? POOL_WATER_ID : id;
    float shape = tag + float(surfaceId) * 4096.0;
    float tagDx = dFdx(shape);
    float tagDy = dFdy(shape);
    vec3 normalDx = dFdx(material.normal);
    vec3 normalDy = dFdy(material.normal);
    if (packed) {
        float shear = dFdy(fragCoord.x);
        normalDx *= 0.5;
        normalDy -= tagDx == 0.0 ? normalDx * shear : vec3(0.0);
    }
    vec3 anchor;
    bool reflective;
    ViewPose prior = loadView(iChannel1, 5);
    uint historyTag = uint(int(tag) + 2048);
    PrimaryShadow receiver = PrimaryShadow(point, vec2(-1.0), historyTag, false);
    bool stablePose = !wet && hit.surface == SOLID && !glass && dot(material.normal, SUN_DIRECTION) > 0.0;
    if (stablePose) {
        float lift = surfaceEpsilon(hit.t);
        vec3 unjittered = view.basis * vec3((fragCoord - iResolution.xy * 0.5) * pixel, 1.0);
        float den = dot(unjittered, hit.normal);
        vec3 stablePoint = point;
        if (abs(den) > 1e-8) {
            float t = dot(point - view.position, hit.normal) / den;
            if (t > 0.0 && t < FAR) {
                vec3 alternative = view.position + unjittered * t;
                ivec3 inside = ivec3(floor(galleryWorld(alternative - hit.normal * 0.01)));
                ivec3 outside = ivec3(floor(galleryWorld(alternative + hit.normal * 0.01)));
                ivec2 atlas = voxelAtlasOrigin(textureSize(iChannel0, 0));
                if (repoPoolSolidId(inside) == surfaceId &&
                    (all(equal(inside, hit.cell)) || opaqueAt(iChannel0, atlas, inside)) &&
                    !opaqueAt(iChannel0, atlas, outside)) {
                    stablePoint = clampedSurfacePoint(alternative, hit.normal, vec3(inside), false);
                }
            }
        }
        receiver.origin = stablePoint + lift * hit.normal;
        receiver.historyEnabled = validMotion;
        if (validMotion) receiver.historyPixel = projected(prior, stablePoint, iResolution.xy, pixel);
    }
    ShadowState shadow;
    vec3 diffuseFallback;
    vec3 color = traceView(ray, hit, point, wet, material, id, dx, dy,
        tagDx == 0.0 ? normalDx : vec3(0.0), tagDy == 0.0 ? normalDy : vec3(0.0), spread,
        repoSkyObserver(view.position), receiver, fragCoord, shadow, anchor, reflective, diffuseFallback);
    bool validColor = finiteRadiance(color);
    color = clamp(validColor ? color : finiteRadiance(diffuseFallback) ? diffuseFallback : vec3(0.0),
        vec3(0.0), vec3(65504.0));

    bool moved = any(notEqual(view.position, prior.position)) || any(notEqual(view.basis[2], prior.basis[2]));
    vec2 velocity = vec2(0.0);
    if (moved && validMotion) {
        vec3 reprojection = hit.surface == SKY ? view.position + ray.direction * 65504.0
            : hit.surface == WATER ? anchor : view.position + ray.direction * hit.t;
        vec2 a = projected(view, reprojection, iResolution.xy, pixel);
        vec2 b = projected(prior, reprojection, iResolution.xy, pixel);
        validMotion = validMotion && min(a.x, b.x) > -1e7 && wet == waterAt(iChannel0, prior.position) &&
            all(lessThan(abs(a), vec2(1e7))) && all(lessThan(abs(b), vec2(1e7)));
        velocity = validMotion ? b - a : vec2(0.0);
    }
    bool neutral = surfaceId == POOL_WALL_ID;
    vec3 accumulated = resolveTemporal(color, storageCoord, fragCoord, velocity, historySize, hit, historyTag, validMotion && validColor, reflective, glass, moved,
        atlasState.a <= float(GI_SETTLED + 3), packed);
    fragColor = validColor ? encodeHistory(accumulated, historyTag, neutral,
        uint(round(clamp(shadow.mean, 0.0, 1.0) * 255.0)) | (uint(shadow.count) << 8u)) : vec4(color, 0.0);
}
