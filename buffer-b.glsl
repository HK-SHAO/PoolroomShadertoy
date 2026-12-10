// SPDX-FileCopyrightText: 2026 HK-SHAO
// SPDX-License-Identifier: GPL-3.0-only

const float CONTROL_RADIUS = 0.20;
const float CONTROL_SKIN = 0.0004;
const float CONTROL_CONTACT_GAP = 0.00001;
const float CONTROL_CROUCH = 0.63;
const float CONTROL_HEAD = 0.11;
const float CONTROL_GRAVITY = 9.81;
const float CONTROL_GROUND_PROBE = 0.04;
const float CONTROL_STEP = 0.26;
const float CONTROL_CHARGE = 0.32;

struct ControlBody {
    vec3 eye;
    vec3 velocity;
    float eyeHeight;
    float stanceVelocity;
    float charge;
    float coil;
    float coilVelocity;
    float sprint;
};

const uint CONTROL_KEY_FORWARD = 3u;
const uint CONTROL_KEY_BACK = 3u << 2u;
const uint CONTROL_KEY_LEFT = 3u << 4u;
const uint CONTROL_KEY_RIGHT = 3u << 6u;
const uint CONTROL_KEY_CROUCH = 7u << 8u;
const uint CONTROL_KEY_SPRINT = 1u << 11u;
const uint CONTROL_KEY_JUMP = 3u << 12u;
const uint CONTROL_KEY_LOOK_LEFT = 1u << 14u;
const uint CONTROL_KEY_LOOK_RIGHT = 1u << 15u;
const uint CONTROL_KEY_LOOK_DOWN = 1u << 16u;
const uint CONTROL_KEY_LOOK_UP = 1u << 17u;

float controlAxis(uint keys, uint positive, uint negative) {
    return float((keys & positive) != 0u) - float((keys & negative) != 0u);
}

bool controlMousePositive(float value) {
    return (floatBitsToUint(value) & 0x80000000u) == 0u;
}

bool controlSolid(ivec2 atlas, ivec3 cell) {
    return opaqueAt(iChannel0, atlas, cell);
}

bool controlWater(ivec2 atlas, vec3 eye) {
    ivec3 cell = ivec3(floor(galleryWorld(eye)));
    if (cell.x < 0 || cell.x >= 16 || cell.z < 0 || cell.z >= 128) return false;
    uint wet = columnMask(iChannel0, atlas, ivec2(cell.x, 3), cell.z >> 5).y;
    return (wet & (1u << uint(cell.z & 31))) != 0u;
}

vec2 controlGap(vec2 p, vec2 cell) {
    return max(max(cell - p, p - cell - 1.0), vec2(0.0));
}

float controlVerticalGap(float y, float eyeHeight, int cell) {
    return max(0.0, max(float(cell) - (y + CONTROL_HEAD - CONTROL_RADIUS),
       y - eyeHeight + CONTROL_RADIUS - float(cell + 1)));
}

bool controlOverlap(ivec2 atlas, vec3 eye, float eyeHeight) {
    vec3 p = galleryWorld(eye);
    ivec3 lo = ivec3(floor(p - vec3(CONTROL_RADIUS, eyeHeight, CONTROL_RADIUS)));
    ivec3 hi = ivec3(floor(p + vec3(CONTROL_RADIUS, CONTROL_HEAD, CONTROL_RADIUS)));
    const float reach = CONTROL_RADIUS - CONTROL_SKIN;
    for (int z = lo.z; z <= hi.z; ++z) {
        for (int x = lo.x; x <= hi.x; ++x) {
            vec2 gap = controlGap(p.xz, vec2(x, z));
            float remaining = reach * reach - dot(gap, gap);
            for (int y = lo.y; y <= hi.y; ++y) {
                float dy = controlVerticalGap(p.y, eyeHeight, y);
                if (dy * dy < remaining && controlSolid(atlas, ivec3(x, y, z))) return true;
            }
        }
    }
    return false;
}

void controlLeaveTour(inout ControlBody body, ivec2 atlas) {
    if (!controlOverlap(atlas, body.eye, body.eyeHeight)) return;
    if (body.eye.y < 0.0 && controlWater(atlas, body.eye)) body.eyeHeight = CONTROL_CROUCH;
    if (!controlOverlap(atlas, body.eye, body.eyeHeight)) return;

    float low = 0.0;
    float high = CONTROL_SKIN * 16.0;
    for (int i = 0; i < 9; ++i) {
        if (!controlOverlap(atlas, body.eye + vec3(0.0, high, 0.0), body.eyeHeight)) {
            for (int j = 0; j < 8; ++j) {
                float lift = 0.5 * (low + high);
                if (controlOverlap(atlas, body.eye + vec3(0.0, lift, 0.0), body.eyeHeight)) low = lift;
                else high = lift;
            }
            body.eye.y += high + CONTROL_CONTACT_GAP;
            return;
        }
        low = high;
        high *= 2.0;
    }
}

float controlVerticalSweep(ivec2 atlas, vec3 eye, float eyeHeight, float displacement) {
    if (displacement == 0.0) return 0.0;
    vec3 p = galleryWorld(eye);
    float stop = p.y + displacement;
    ivec3 lo = ivec3(floor(vec3(p.x - CONTROL_RADIUS, min(p.y, stop) - eyeHeight, p.z - CONTROL_RADIUS)));
    ivec3 hi = ivec3(floor(vec3(p.x + CONTROL_RADIUS, max(p.y, stop) + CONTROL_HEAD, p.z + CONTROL_RADIUS)));
    const float reach = CONTROL_RADIUS - CONTROL_SKIN;
    for (int z = lo.z; z <= hi.z; ++z) {
        for (int x = lo.x; x <= hi.x; ++x) {
            vec2 gap = controlGap(p.xz, vec2(x, z));
            float remaining = reach * reach - dot(gap, gap);
            if (remaining <= 0.0) continue;
            float curve = CONTROL_RADIUS - sqrt(remaining);
            for (int y = lo.y; y <= hi.y; ++y) {
                if (!controlSolid(atlas, ivec3(x, y, z))) continue;
                float lower = float(y) - CONTROL_HEAD + curve;
                float upper = float(y + 1) + eyeHeight - curve;
                float below = lower - CONTROL_CONTACT_GAP;
                float above = upper + CONTROL_CONTACT_GAP;
                if (displacement > 0.0 && upper > p.y && below < stop) stop = max(p.y, below);
                if (displacement < 0.0 && lower < p.y && above > stop) {
                    float penetration = upper - p.y;
                    stop = max(stop, penetration <= 4.0 * CONTROL_CONTACT_GAP ? above : p.y);
                }
            }
        }
    }
    float travel = stop - p.y;
    if (displacement < 0.0 && travel > 0.0 && controlOverlap(atlas, eye + vec3(0.0, travel, 0.0), eyeHeight)) {
        return 0.0;
    }
    return travel;
}

float controlRoundedEntry(vec2 p, vec2 delta, vec2 cell, float radius, float speedSquared, float limit) {
    vec2 lo = cell - radius;
    vec2 hi = cell + (1.0 + radius);
    float enter = 0.0;
    float exit = limit;
    for (int axis = 0; axis < 2; ++axis) {
        if (abs(delta[axis]) < 0.0000001) {
            if (p[axis] <= lo[axis] || p[axis] >= hi[axis]) return limit;
        } else {
            float a = (lo[axis] - p[axis]) / delta[axis];
            float b = (hi[axis] - p[axis]) / delta[axis];
            enter = max(enter, min(a, b));
            exit = min(exit, max(a, b));
        }
    }
    if (enter >= exit) return limit;
    if (enter == 0.0 && dot(p - clamp(p, cell, cell + 1.0), delta) > 0.0) return limit;
    vec2 point = p + delta * enter;
    bvec2 within = bvec2(point.x >= cell.x && point.x <= cell.x + 1.0,
                         point.y >= cell.y && point.y <= cell.y + 1.0);
    if (any(within)) return enter;
    vec2 corner = point - clamp(point, cell, cell + 1.0);
    float c = dot(corner, corner) - radius * radius;
    if (c < 0.0) return enter;
    float b = dot(delta, corner);
    float discriminant = b * b - speedSquared * c;
    if (b >= 0.0 || discriminant <= 0.0) return limit;
    float hit = enter + c / (sqrt(discriminant) - b);
    return hit < exit ? hit : limit;
}

float controlHorizontalSweep(ivec2 atlas, vec3 eye, float eyeHeight, vec2 displacement) {
    float speedSquared = dot(displacement, displacement);
    if (speedSquared < 0.000000000001) return 1.0;
    vec3 p = galleryWorld(eye);
    vec2 delta = vec2(-displacement.x, displacement.y);
    vec3 end = p + vec3(delta.x, 0.0, delta.y);
    ivec3 lo = ivec3(floor(min(p, end) - vec3(CONTROL_RADIUS, eyeHeight, CONTROL_RADIUS)));
    ivec3 hi = ivec3(floor(max(p, end) + vec3(CONTROL_RADIUS, CONTROL_HEAD, CONTROL_RADIUS)));
    float fraction = 1.0;
    const float reach = CONTROL_RADIUS - CONTROL_SKIN;
    for (int y = lo.y; y <= hi.y; ++y) {
        float dy = controlVerticalGap(p.y, eyeHeight, y);
        float remaining = reach * reach - dy * dy;
        if (remaining <= 0.0) continue;
        float radius = sqrt(remaining);
        for (int z = lo.z; z <= hi.z; ++z) {
            for (int x = lo.x; x <= hi.x; ++x) {
                if (!controlSolid(atlas, ivec3(x, y, z))) continue;
                fraction = controlRoundedEntry(p.xz, delta, vec2(x, z), radius, speedSquared, fraction);
                if (fraction == 0.0) return 0.0;
            }
        }
    }
    return fraction == 1.0 ? 1.0 : max(0.0, fraction - CONTROL_CONTACT_GAP * inversesqrt(speedSquared));
}

vec2 controlSlide(ivec2 atlas, vec3 eye, float eyeHeight, vec2 delta) {
    vec2 xFirst = vec2(0.0);
    vec2 zFirst = vec2(0.0);
    int count = delta.x == 0.0 || delta.y == 0.0 ? 1 : 5;
    for (int test = 0; test < count; ++test) {
        bool x = (test & 1) != 0;
        vec2 offset = test <= 2 ? vec2(0.0) : x ? vec2(0.0, zFirst.y) : vec2(xFirst.x, 0.0);
        vec3 origin = eye + vec3(offset.x, 0.0, offset.y);
        vec2 step = test == 0 ? delta : x ? vec2(delta.x, 0.0) : vec2(0.0, delta.y);
        float fraction = controlHorizontalSweep(atlas, origin, eyeHeight, step);
        if (test == 0) {
            if (fraction == 1.0 || count == 1) return delta * fraction;
        } else if (test == 1) xFirst.x = delta.x * fraction;
        else if (test == 2) zFirst.y = delta.y * fraction;
        else if (test == 3) zFirst.x = delta.x * fraction;
        else xFirst.y = delta.y * fraction;
    }
    return dot(zFirst, zFirst) > dot(xFirst, xFirst) ? zFirst : xFirst;
}

void controlSpring(inout float p, inout float v, float target, float frequency, float dt) {
    float offset = p - target;
    float change = (v + frequency * offset) * dt;
    float decay = exp(-frequency * dt);
    p = target + (offset + change) * decay;
    v = (v - frequency * change) * decay;
}

vec2 controlApproach(vec2 velocity, vec2 target, float acceleration, float dt) {
    vec2 delta = target - velocity;
    float distance = length(delta);
    if (distance < 0.00001) return target;
    float travel = acceleration * dt;
    float linear = max(0.0, distance - 1.4);
    float amount = travel <= linear ? travel
        : linear + (distance - linear) * (1.0 - exp(-(travel - linear) / 1.4));
    return velocity + delta * (amount / distance);
}

float controlSpeed(float stance, float retreat, float sprint, bool wet) {
    vec2 upright = wet ? mix(vec2(0.65, 0.39), vec2(1.45, 0.69), sprint)
                       : mix(vec2(1.22, 0.86), vec2(3.60, 2.70), sprint);
    vec2 crouched = wet ? upright * vec2(0.77 / 1.22, 0.56 / 0.86)
                        : mix(vec2(0.77, 0.56), vec2(1.90, 1.30), sprint);
    vec2 speed = mix(crouched, upright, stance);
    return mix(speed.x, speed.y, retreat);
}

bool controlOnFloor(ivec2 atlas, vec3 eye, float eyeHeight) {
    return controlVerticalSweep(atlas, eye, eyeHeight, -CONTROL_GROUND_PROBE) > -0.03999;
}

bool controlBank(ivec2 atlas, vec3 eye, float eyeHeight, vec2 direction) {
    if (dot(direction, direction) == 0.0) return false;
    vec3 ledge = vec3(eye.x, eyeHeight, eye.z);
    ledge.xz += direction * (CONTROL_RADIUS + 0.05);
    return controlVerticalSweep(atlas, ledge, eyeHeight, -CONTROL_RADIUS) > -CONTROL_RADIUS + 0.00001
        && !controlOverlap(atlas, ledge, eyeHeight);
}

void controlWalk(inout ControlBody body, ivec2 atlas, vec2 direction, float retreat,
                 bool crouch, bool sprint, bool jump, bool released, float dt) {
    bool onFloor = controlOnFloor(atlas, body.eye, body.eyeHeight);
    bool overWater = controlWater(atlas, body.eye);
    bool wet = overWater && body.eye.y < body.eyeHeight;
    float standingHead = body.eye.y - body.eyeHeight + CONTROL_STAND + CONTROL_HEAD;
    bool swimming = wet && (!onFloor || standingHead < 0.0);
    if (!swimming) {
        float height = body.eyeHeight;
        controlSpring(body.eyeHeight, body.stanceVelocity, crouch ? CONTROL_CROUCH : CONTROL_STAND,
                      crouch ? 16.0 : 12.0, dt);
        body.eyeHeight = clamp(body.eyeHeight, CONTROL_CROUCH, CONTROL_STAND);
        vec3 moved = body.eye + vec3(0.0, body.eyeHeight - height, 0.0);
        if (body.eyeHeight > height && controlOverlap(atlas, moved, body.eyeHeight)) {
            body.eyeHeight = height;
            body.stanceVelocity = 0.0;
        } else {
            body.eye = moved;
        }
    } else {
        body.stanceVelocity = 0.0;
    }

    float effort = smoothstep(0.0, CONTROL_CHARGE, body.charge);
    bool jumpSupported = onFloor && !swimming && !crouch;
    if (released && jumpSupported) {
        body.velocity.y = sqrt(2.0 * CONTROL_GRAVITY * mix(0.12, 0.38, effort));
        onFloor = false;
    }
    body.charge = jump && jumpSupported ? min(CONTROL_CHARGE, body.charge + dt) : 0.0;
    float dip = 0.18 * smoothstep(0.0, CONTROL_CHARGE, body.charge);
    controlSpring(body.coil, body.coilVelocity, dip, dip > 0.0 ? 24.0 : 32.0, dt);

    float stance = clamp((body.eyeHeight - CONTROL_CROUCH) / (CONTROL_STAND - CONTROL_CROUCH), 0.0, 1.0);
    body.sprint = mix(body.sprint, float(sprint), 1.0 - exp(-(sprint ? 6.0 : 8.0) * dt));
    float speed = controlSpeed(stance, retreat, body.sprint, wet);
    float immersion = clamp((body.eyeHeight - body.eye.y) / (body.eyeHeight + CONTROL_HEAD), 0.0, 1.0);
    vec2 target = direction * speed;
    if (swimming) {
        body.velocity.xz = mix(body.velocity.xz, target, 1.0 - exp(-(8.0 + 10.0 * immersion) * dt));
    } else if (onFloor || dot(direction, direction) > 0.0) {
        body.velocity.xz = controlApproach(body.velocity.xz, target, onFloor ? 16.0 : 3.5, dt);
    }

    bool climbing = overWater && !crouch && body.eye.y > -0.3 &&
                     body.eye.y <= body.eyeHeight + 0.006 && controlBank(atlas, body.eye, body.eyeHeight, direction);
    float verticalDistance;
    if (climbing) {
        verticalDistance = max(0.0, min(1.2 * dt, body.eyeHeight - body.eye.y));
        body.velocity.y = 0.0;
    } else if (swimming) {
        float clearance = jump ? 0.3 : 0.08;
        float descent = 0.25 + 3.0 * (1.0 - immersion);
        float targetY = clamp((clearance - body.eye.y) * (jump ? 3.0 : 1.2),
                              jump ? -0.25 : -descent, jump ? 1.25 : 0.75);
        if (crouch) targetY = -max(1.3, descent);
        else if (!jump && body.eye.y > 0.33 && immersion < 0.7) targetY = -descent;
        float next = mix(body.velocity.y, targetY, 1.0 - exp(-(4.0 + 6.0 * immersion) * dt));
        next = max(max(-8.0, min(0.0, body.velocity.y) - CONTROL_GRAVITY * dt), next);
        verticalDistance = (body.velocity.y + next) * (0.5 * dt);
        body.velocity.y = next;
    } else {
        verticalDistance = (body.velocity.y - 0.5 * CONTROL_GRAVITY * dt) * dt;
        body.velocity.y = max(-16.0, body.velocity.y - CONTROL_GRAVITY * dt);
    }

    vec2 delta = body.velocity.xz * dt;
    if (crouch && onFloor && !swimming) {
        vec3 ahead = body.eye;
        ahead.xz += delta;
        if (controlVerticalSweep(atlas, ahead, body.eyeHeight, -CONTROL_STEP) <= -0.25999) {
            body.velocity.xz = vec2(0.0);
            delta = vec2(0.0);
        }
    }
    if (climbing) body.eye.y += controlVerticalSweep(atlas, body.eye, body.eyeHeight, verticalDistance);
    vec2 moved = controlSlide(atlas, body.eye, body.eyeHeight, delta);
    if (abs(moved.x - delta.x) > 0.0001) body.velocity.x = 0.0;
    if (abs(moved.y - delta.y) > 0.0001) body.velocity.z = 0.0;
    body.eye.xz += moved;
    if (!climbing) {
        float travel = controlVerticalSweep(atlas, body.eye, body.eyeHeight, verticalDistance);
        body.eye.y += travel;
        if (abs(travel - verticalDistance) > 0.00001) body.velocity.y = 0.0;
    }
}

const int POOL_CONTROL_TEXELS = REPO_ATLAS_STATE.x;
const uint CONTROL_MOVING = 1u;
const uint CONTROL_DRAG = 2u;
const uint CONTROL_JUMP_HELD = 4u;
const uint CONTROL_RESET_HELD = 8u;
const uint CONTROL_BLOCK_DRAG = 16u;
const uint CONTROL_KEY_SHIFT = 5u;

float repoLensState(vec3 eye, float state, bool enabled) {
    if (!enabled || !(iTime >= 0.0)) return 0.0;
    float now = iTime + LENS_STAMP_BIAS;
    state = abs(state) <= now ? state : 0.0;
    if (waterAt(iChannel0, eye)) return state <= -LENS_STAMP_BIAS ? state : -now;
    if (state <= -LENS_STAMP_BIAS) return now + state >= LENS_WET_TIME ? now : 0.0;
    return state >= LENS_STAMP_BIAS && now - state < LENS_MAX_AGE ? state : 0.0;
}

const int TOUR_KEYS = 16;
const float TOUR_DURATION = 114.21;
const float TOUR_SPEED = 2.0;
const vec4 TOUR_POSE[TOUR_KEYS] = vec4[](
    vec4(4.0, 1.38, -24.0, 0.0),
    vec4(3.95, 1.44, -19.0, -0.12),
    vec4(1.55, 2.35, -15.15, -0.55),
    vec4(0.06, -0.45, -10.57, -0.1),
    vec4(0.11, -0.33, -3.49, 0.0),
    vec4(0.13, -0.48, 3.52, 0.0),
    vec4(0.03, 1.83, 9.23, 0.05),
    vec4(0.6, 1.93, 32.36, -0.45),
    vec4(0.26, -2.1, 39.57, -2.6),
    vec4(-0.39, 1.75, 33.24, -3.3),
    vec4(0.88, 3.7, 15.0, -3.2),
    vec4(-0.05, -0.43, 4.67, -3.14),
    vec4(0.01, -0.3, -3.2, -3.1),
    vec4(-0.27, -0.35, -10.78, -3.0),
    vec4(3.38, 2.45, -15.05, -1.2),
    vec4(4.0, 1.44, -19.2, -0.115));
const vec2 TOUR_TIME_PITCH[TOUR_KEYS] = vec2[](
    vec2(0.0, 0.0),
    vec2(5.29, -0.03),
    vec2(11.53, -0.45),
    vec2(17.06, 0.05),
    vec2(22.19, 0.28),
    vec2(27.6, 0.1),
    vec2(33.46, 0.03),
    vec2(50.12, -0.48),
    vec2(58.38, 0.55),
    vec2(65.7, 0.0),
    vec2(78.54, -0.22),
    vec2(87.36, 0.05),
    vec2(93.82, 0.25),
    vec2(99.94, 0.1),
    vec2(105.44, -0.1),
    vec2(109.03, -0.029));

vec4 tourKey(int index, out float pitch, out float time) {
    int key = (index + TOUR_KEYS) % TOUR_KEYS;
    float lap = float((index + TOUR_KEYS) / TOUR_KEYS - 1);
    pitch = TOUR_TIME_PITCH[key].y;
    time = TOUR_TIME_PITCH[key].x + lap * TOUR_DURATION;
    return TOUR_POSE[key];
}

vec4 tourPose(float clock, out float pitch) {
    int segment = 0;
    for (int i = 1; i < TOUR_KEYS; ++i) segment += int(clock >= TOUR_TIME_PITCH[i].x);
    vec4 p[4];
    float a[4];
    float t[4];
    for (int i = 0; i < 4; ++i) p[i] = tourKey(segment + i - 1, a[i], t[i]);
    vec4 q[3];
    float b[3];
    for (int i = 0; i < 3; ++i) {
        float w = (clock - t[i]) / (t[i + 1] - t[i]);
        q[i] = mix(p[i], p[i + 1], w);
        b[i] = mix(a[i], a[i + 1], w);
    }
    float u = (clock - t[0]) / (t[2] - t[0]);
    float v = (clock - t[1]) / (t[3] - t[1]);
    float w = (clock - t[1]) / (t[2] - t[1]);
    pitch = mix(mix(b[0], b[1], u), mix(b[1], b[2], v), w);
    return mix(mix(q[0], q[1], u), mix(q[1], q[2], v), w);
}

vec4 repoLockedControlFrame(int slot, bool prepared) {
    if (slot == 0) return vec4(SPAWN_EYE, prepared ? 1.0 : -1.0);
    if (slot == 1 || slot == 6) return vec4(SPAWN_ANGLES, 0.0, 1.0);
    if (slot == 2) return vec4(0.0, 0.0, 0.0, CONTROL_STAND);
    if (slot == 3) {
        vec2 keyboard = texelFetch(iChannel0, REPO_KEYBOARD_STATE, 0).xy;
        bool pointer = controlMousePositive(iMouse.z) && any(notEqual(iMouse, vec4(0.0)));
        uint flags = (uint(keyboard.x) << CONTROL_KEY_SHIFT) |
            uint(keyboard.y > 0.5) * CONTROL_RESET_HELD | uint(pointer) * CONTROL_BLOCK_DRAG;
        return vec4(0.0, 0.0, 0.0, float(flags));
    }
    if (slot == 4 || slot == 5) return vec4(SPAWN_EYE, float(slot == 5 && prepared));
    if (slot == 8) return vec4(0.0, 1.0, 0.0, 1.0);
    return vec4(0.0, 0.0, 0.0, iTime);
}

vec4 repoControlFrame(int slot, bool atlasReady) {
    vec4 previous = texelFetch(iChannel1, ivec2(0, 0), 0);
    vec4 previousAngles = texelFetch(iChannel1, ivec2(1, 0), 0);
    vec4 velocity = texelFetch(iChannel1, ivec2(2, 0), 0);
    vec4 inputState = texelFetch(iChannel1, ivec2(3, 0), 0);
    vec4 physical = texelFetch(iChannel1, ivec2(4, 0), 0);
    vec4 motion = texelFetch(iChannel1, ivec2(7, 0), 0);
    vec4 tour = texelFetch(iChannel1, ivec2(8, 0), 0);
    bool valid = iFrame > 0 && previous.w == 1.0 && all(lessThan(abs(previous.xyz), vec3(256.0))) &&
        (previousAngles.w <= 0.5 || all(equal(previous.xyz, SPAWN_EYE))) &&
        all(lessThan(abs(physical), vec4(256.0))) && all(lessThanEqual(abs(previousAngles.xy), vec2(TAU))) &&
        all(lessThan(abs(velocity.xyz), vec3(32.0))) && velocity.w >= CONTROL_CROUCH && velocity.w <= CONTROL_STAND &&
        all(lessThan(abs(motion.xyz), vec3(32.0))) && (floatBitsToUint(motion.w) & 0x7fffffffu) < 0x7f800000u &&
        all(lessThan(abs(inputState.xyz), vec3(256.0))) && inputState.w >= 0.0 && inputState.w < 8388608.0;
    uint flags = valid ? uint(inputState.w) : 0u;
    vec2 keyboard = texelFetch(iChannel0, REPO_KEYBOARD_STATE, 0).xy;
    bool resetHeld = keyboard.y > 0.5;
    bool reset = resetHeld && (flags & CONTROL_RESET_HELD) == 0u;
    bool restore = valid && !reset && physical.y > -12.0 && iTime >= motion.w;
    vec3 previousEye = valid ? previous.xyz : SPAWN_EYE;
    vec2 oldAngles = valid ? previousAngles.xy : SPAWN_ANGLES;
    if (slot == 5) return vec4(previousEye, float(restore && atlasReady));
    if (slot == 6) {
        float duration = 0.0;
        if (restore && atlasReady) {
            if (previousAngles.z <= -LENS_STAMP_BIAS) {
                duration = mix(LENS_FILM_MAX, LENS_FILM_MIN, abs(cos(oldAngles.y)));
            } else if (previousAngles.z >= LENS_STAMP_BIAS) {
                duration = texelFetch(iChannel1, ivec2(6, 0), 0).z;
            }
        }
        return vec4(oldAngles, duration, float(!valid || previousAngles.w > 0.5));
    }

    uint held = uint(keyboard.x);
    uint blocked = (reset || !restore) ? held : (flags >> CONTROL_KEY_SHIFT) & held;
    uint keys = held & ~blocked;
    bool jump = (keys & CONTROL_KEY_JUMP) != 0u;
    bool crouch = (keys & CONTROL_KEY_CROUCH) != 0u;
    bool sprint = (keys & CONTROL_KEY_SPRINT) != 0u;
    bool pointerDown = controlMousePositive(iMouse.z) && any(notEqual(iMouse, vec4(0.0)));
    bool click = pointerDown && controlMousePositive(iMouse.w);
    bool blockDrag = pointerDown && (!restore || ((flags & CONTROL_BLOCK_DRAG) != 0u && !click));
    bool drag = pointerDown && !blockDrag;
    vec2 mouse = iMouse.xy / max(iResolution.y, 1.0);
    float dt = iTime > motion.w ? clamp(iTimeDelta, 0.0, 0.05) : 0.0;
    vec2 angles = SPAWN_ANGLES;
    ControlBody body = ControlBody(SPAWN_EYE, vec3(0.0), CONTROL_STAND, 0.0, 0.0, 0.0, 0.0, 0.0);
    if (restore) {
        angles = previousAngles.xy;
        body = ControlBody(physical.xyz, velocity.xyz, velocity.w, physical.w,
                           inputState.z, motion.x, motion.y, motion.z);
    }

    bool tourState = tour.w == 1.0 && tour.x >= 0.0 && tour.x < TOUR_DURATION &&
        (tour.y == 0.0 || tour.y == 1.0);
    bool touring = !restore || !tourState || tour.y == 1.0;
    bool leftTour = touring && (keys != 0u || drag) && restore && atlasReady;
    if (leftTour) touring = false;
    float clock = touring && restore && tourState ? mod(tour.x + TOUR_SPEED * dt, TOUR_DURATION) : 0.0;
    if (touring) {
        float pitch;
        vec4 pose = tourPose(clock, pitch);
        angles = vec2(mod(pose.w + TAU * 0.5, TAU) - TAU * 0.5, pitch);
        body = ControlBody(pose.xyz, vec3(0.0), CONTROL_STAND, 0.0, 0.0, 0.0, 0.0, 0.0);
    }

    bool engaged = restore && (flags & CONTROL_MOVING) != 0u;
    if (!reset && !touring) {
        ivec2 atlas = voxelAtlasOrigin(textureSize(iChannel0, 0));
        if (leftTour) controlLeaveTour(body, atlas);
        vec2 look = vec2(controlAxis(keys, CONTROL_KEY_LOOK_RIGHT, CONTROL_KEY_LOOK_LEFT),
                         controlAxis(keys, CONTROL_KEY_LOOK_UP, CONTROL_KEY_LOOK_DOWN)) * (2.2 * dt);
        if (atlasReady && drag && !click && (flags & CONTROL_DRAG) != 0u) look += (mouse - inputState.xy) * 2.51327412;
        if (look.x != 0.0) angles.x = mod(angles.x + look.x + TAU * 0.5, TAU) - TAU * 0.5;
        angles.y = clamp(angles.y + look.y, -1.5697963, 1.5697963);

        vec2 moveInput = vec2(controlAxis(keys, CONTROL_KEY_RIGHT, CONTROL_KEY_LEFT),
                              controlAxis(keys, CONTROL_KEY_FORWARD, CONTROL_KEY_BACK));
        float amount = length(moveInput);
        if (amount > 0.0) moveInput /= amount;
        engaged = engaged || amount > 0.0 || crouch || jump;
        if (engaged && atlasReady && dt > 0.0) {
            vec2 heading = vec2(sin(angles.x), cos(angles.x));
            vec2 direction = vec2(heading.y, -heading.x) * moveInput.x + heading * moveInput.y;
            int steps = int(ceil(dt * 60.0));
            for (int s = 0; s < steps; ++s) {
                controlWalk(body, atlas, direction, max(0.0, -moveInput.y), crouch, sprint, jump,
                            s == 0 && !jump && (flags & CONTROL_JUMP_HELD) != 0u, dt / float(steps));
            }
        }
    }

    vec3 eye = body.eye - vec3(0.0, max(body.coil, 0.0), 0.0);
    bool atSpawn = all(equal(eye, SPAWN_EYE)) && all(equal(angles, SPAWN_ANGLES));
    uint nextFlags = uint(engaged) * CONTROL_MOVING | uint(drag) * CONTROL_DRAG | uint(jump) * CONTROL_JUMP_HELD |
        uint(resetHeld) * CONTROL_RESET_HELD | uint(blockDrag) * CONTROL_BLOCK_DRAG | (blocked << CONTROL_KEY_SHIFT);

    if (slot == 0) return vec4(eye, 1.0);
    if (slot == 1) return vec4(angles, repoLensState(eye, previousAngles.z, restore && atlasReady), float(atSpawn));
    if (slot == 2) return vec4(body.velocity, body.eyeHeight);
    if (slot == 3) return vec4(mouse, body.charge, float(nextFlags));
    if (slot == 4) return vec4(body.eye, body.stanceVelocity);
    if (slot == 8) return vec4(clock, float(touring), 0.0, 1.0);
    return vec4(body.coil, body.coilVelocity, body.sprint, iTime);
}

vec4 waveAt(vec2 xz, ivec2 size, int tile) {
    return repoAtlasSample(iChannel0, waterAtlasCoord(xz, tile), size, repoHardwareLinear);
}

struct WaveRow {
    vec2 origin;
    float xScale;
};

WaveRow waveRow(float z, int tile) {
    float segment = clamp((z - START) / BAY, 0.0, float(WATER_SHEETS) - 0.0001);
    int sheet = int(segment);
    float right = sheet == 3 || sheet == 4 ? 6.64 : WATER_MAP_HALF_WIDTH;
    vec2 origin = vec2(waterAtlasOrigin(sheet, tile)) + 1.0;
    origin.y += fract(segment) * float(tile - 2);
    return WaveRow(origin, 1.0 / (right + WATER_MAP_HALF_WIDTH));
}

vec2 waveCoord(float x, WaveRow row, int tile) {
    return row.origin + vec2(clamp((x + WATER_MAP_HALF_WIDTH) * row.xScale, 0.0, 1.0) * float(tile - 2), 0.0);
}

vec4 waveSample(float x, WaveRow row, ivec2 size, int tile) {
    return repoAtlasSample(iChannel0, waveCoord(x, row, tile), size, repoHardwareLinear);
}

vec3 photonTransmission(vec2 coord, vec2 illumination) {
    if (illumination.x == 0.0) return vec3(illumination.y);
    vec2 at = coord - 0.5;
    ivec2 cell = ivec2(floor(at));
    vec2 f = fract(at);
    vec3 tint = vec3(0.0);
    for (int y = 0; y < 2; ++y) {
        for (int x = 0; x < 2; ++x) {
            vec2 state = texelFetch(iChannel0, cell + ivec2(x, y), 0).zw;
            uint rgb = uint(state.x);
            vec3 value = rgb == 0u ? vec3(state.y) : vec3(uvec3(rgb, rgb >> 8u, rgb >> 16u) & 255u) / 255.0;
            vec2 weight = mix(1.0 - f, f, vec2(x, y));
            tint += value * weight.x * weight.y;
        }
    }
    return tint;
}

vec2 quadraticSpline(vec2 q) {
    vec2 a = abs(q);
    vec2 d = max(vec2(1.5) - a, vec2(0.0));
    return mix(0.5 * d * d, 0.75 - a * a, lessThan(a, vec2(0.5)));
}

mat2 unpackPhotonFootprint(vec2 shape) {
    return mat2(unpackHalf2x16(floatBitsToUint(shape.x)) - 64.0,
                unpackHalf2x16(floatBitsToUint(shape.y)) - 64.0);
}

vec2 receiverUv(vec3 p, int axis) {
    if (axis == 0) return p.yz;
    if (axis == 2) return p.xy;
    return p.xz;
}

vec3 photonRay(vec2 slope, bool reflected) {
    const float eta = 1.0 / WATER_IOR;
    vec3 raw = vec3(-slope.x, 1.0, -slope.y);
    float n2 = dot(raw, raw);
    float incident = dot(raw, SUN_DIRECTION);
    if (reflected) return raw * (2.0 * incident / n2) - SUN_DIRECTION;
    float tangent = eta * incident;
    return raw * ((tangent - sqrt((1.0 - eta * eta) * n2 + tangent * tangent)) / n2) - eta * SUN_DIRECTION;
}

float pathDistance(vec3 receiver, vec2 source, vec3 ray, int axis, bool reflected) {
    if (axis == 0) return (receiver.x - source.x) / max(ray.x, 0.01);
    if (axis == 2) return (receiver.z - source.y) / max(ray.z, 0.01);
    float vertical = reflected ? max(ray.y, 0.02) : min(ray.y, -0.02);
    return receiver.y / vertical;
}

vec2 projectedPhoton(vec3 receiver, vec2 source, vec3 ray, int axis, bool reflected) {
    float distance = pathDistance(receiver, source, ray, axis, reflected);
    return receiverUv(vec3(source.x, axis == 2 ? 0.002 : 0.0, source.y) + ray * distance, axis);
}

vec2 sourceSearch(vec3 receiver, vec3 planar, bool vertical, bool reflected, ivec2 size, int tile) {
    vec2 source = receiver.xz - planar.xz * (receiver.y / planar.y);
    if (!vertical && !reflected) return source;
    vec2 guess = source;
    for (int i = 0; i < 3; ++i) {
        vec3 ray = photonRay(waveAt(guess, size, tile).xy, reflected);
        if ((reflected ? ray.y : -ray.y) <= 0.02) break;
        vec2 proposal = receiver.xz - ray.xz * (receiver.y / ray.y);
        guess = mix(guess, clamp(proposal, source - 0.7, source + 0.7), 0.55);
    }
    return guess;
}

bool causticReceiver(vec3 point, vec3 normal);

vec4 causticSourceSpan(float sourceZ, ivec2 size, int tile) {
    float segment = clamp((sourceZ - START) / BAY, 0.0, float(WATER_SHEETS) - 0.0001);
    int row = int(floor(0.5 + fract(segment) * float(tile - 2)));
    return texelFetch(iChannel0, causticSpanAddress(int(segment), row, tile, size), 0);
}

bool photonOccluded(vec3 start, vec3 ray, vec3 point, float distance, bool reflected) {
    float nearZ = min(start.z, point.z);
    float farZ = max(start.z, point.z);
    if (reflected && ray.x > 0.01 && point.x <= INNER_WALL && point.y <= ROOF && distance > 0.004 &&
        nearZ > 1.001 && nearZ < 41.999) {
        vec2 time = vec2(0.002, distance - 0.002);
        float overlap = -1.0;
        if (farZ >= 31.999) {
            float endZ = start.z + time.y * ray.z;
            float cap = max(start.z + time.x * ray.z, endZ) - 41.0;
            float roofEntry = max(time.x, (3.0 - start.y) / ray.y);
            float ceiling = min((time.y - roofEntry) * ray.y, max(start.z + roofEntry * ray.z, endZ) - 33.0);
            overlap = max(cap, ceiling);
            if (overlap > 0.0002) return true;
        }
        vec2 column = clamp((vec2(2.5, 3.5) - start.x) / ray.x, time.xx, time.yy);
        if (column.x < column.y) {
            vec2 crossing = start.z + ray.z * column;
            float lower = min(crossing.x, crossing.y);
            if (lower < 39.5) {
                float post = postOverlap(lower, min(max(crossing.x, crossing.y), 39.5), 1.0);
                if (column.y - column.x <= 0.00001 && post >= -0.0002 && (nearZ < 2.001 || farZ >= 31.999)) overlap = 0.0;
                else overlap = max(overlap, post);
            }
        }
        if (abs(overlap) > 0.0002) return overlap > 0.0;
    }
    return traceGallery(iChannel0, makeRay(start + ray * 0.002, ray),
        false, distance - 0.004).surface != SKY;
}

vec3 gatherPhotonsInRange(vec3 receiver, int axis, bool reflected, ivec2 size, int tile, bool spansReady,
                          vec2 sourceZRange, vec2 receiverVariance) {
    bool vertical = axis != 1;
    bool front = axis == 2;
    vec3 planar = photonRay(vec2(0.0), reflected);
    vec2 flatSource = receiver.xz - planar.xz * (receiver.y / planar.y);
    float possible = reflected ? 1.8 : 0.3;
    if (flatSource.x < -POOL_EDGE - possible || flatSource.x > 6.5 + possible) return vec3(0.0);
    if (flatSource.x > POOL_EDGE + possible && (flatSource.y > possible || flatSource.y < -7.0 - possible)) return vec3(0.0);

    bool windowReflection = reflected && sourceZRange.x < WINDOW_Z_MIN;
    float grid = windowReflection ? 16.0 : reflected ? (axis == 0 && receiver.x > 5.0 ? 16.0 : 20.0) : 32.0;
    float spacing = 1.0 / grid;
    vec2 centerAt = windowReflection ? flatSource : sourceSearch(receiver, planar, vertical, reflected, size, tile);
    ivec2 center = ivec2(floor(centerAt * grid));
    vec2 target = receiverUv(receiver, axis);
    vec2 ux = vec2(spacing, 0.0);
    vec2 uz = vec2(0.0, spacing);
    float sigma = reflected ? 0.025 : 0.0115;
    bool occlusion = reflected || vertical || receiver.y < -1.002;
    vec3 light = vec3(0.0);
    int radius = windowReflection ? 42 : reflected ? (front ? 12 : axis == 0 && receiver.x > 5.0 ? 14 : 10) : 5;
    int depthRadius = windowReflection ? 24 : radius;
    int firstZ = max(center.y - depthRadius, int(ceil(sourceZRange.x * grid - 0.5)));
    int lastZ = min(center.y + depthRadius, int(floor(sourceZRange.y * grid - 0.5)));
    vec2 variance = max(vec2(sigma * sigma), receiverVariance);
    vec3 footprint = vec3(variance.x, 0.0, variance.y);
    float limit = front || windowReflection ? 0.6 : reflected ? (axis == 0 && receiver.x > 5.0 ? 0.4 : 0.25) : 0.11;
    for (int z = firstZ; z <= lastZ; ++z) {
        float sourceZ = (float(z) + 0.5) * spacing;
        int lo = center.x - radius;
        int hi = center.x + radius;
        if (spansReady) {
            vec4 span = causticSourceSpan(sourceZ, size, tile);
            if (span.w == 1.0) {
                if (span.y < span.x) continue;
                ivec2 range = ivec2(floor(span.xy * grid - 0.5)) + ivec2(0, 1);
                lo = max(lo, range.x);
                hi = min(hi, range.y);
            }
        }
        float right = sourceZ >= -7.0 && sourceZ < 0.0 ? 6.5 : POOL_EDGE;
        int lowBound = int(ceil(-POOL_EDGE * grid - 0.5));
        int highBound = int(ceil(right * grid - 0.5)) - 1;
        lo = max(lo, lowBound);
        hi = min(hi, highBound);
        lo += (lo ^ z ^ int(front)) & 1;
        if (lo > hi) continue;
        WaveRow row = waveRow(sourceZ, tile);
        WaveRow prevRow = waveRow(sourceZ - spacing, tile);
        WaveRow nextRow = waveRow(sourceZ + spacing, tile);
        for (int x = lo; x <= hi; x += 2) {
            vec2 source = vec2((float(x) + 0.5) * spacing, sourceZ);
            vec2 coord = waveCoord(source.x, row, tile);
            vec4 sampleState = repoAtlasSample(iChannel0, coord, size, repoHardwareLinear);
            if (sampleState.a <= 0.0) continue;
            vec3 ray = photonRay(sampleState.xy, reflected);
            if ((reflected ? ray.y : -ray.y) <= 0.02) continue;
            if (front && ray.z <= 0.016) continue;
            float distance = pathDistance(receiver, source, ray, axis, reflected);
            if (distance <= 0.0 || distance > 12.0) continue;
            vec3 start = vec3(source.x, front ? 0.002 : 0.0, source.y);
            vec3 point = start + ray * distance;
            vec2 error = target - receiverUv(point, axis);
            if (max(abs(error.x), abs(error.y)) > limit) continue;

            vec2 dx = 0.5 * (
                projectedPhoton(receiver, source + ux, photonRay(waveSample(source.x + spacing, row, size, tile).xy, reflected), axis, reflected) -
                projectedPhoton(receiver, source - ux, photonRay(waveSample(source.x - spacing, row, size, tile).xy, reflected), axis, reflected));
            vec2 dz = 0.5 * (
                projectedPhoton(receiver, source + uz, photonRay(waveSample(source.x, nextRow, size, tile).xy, reflected), axis, reflected) -
                projectedPhoton(receiver, source - uz, photonRay(waveSample(source.x, prevRow, size, tile).xy, reflected), axis, reflected));
            mat2 lattice = mat2(dx + dz, dz - dx);
            vec3 covariance = photonFootprintCovariance(lattice, footprint);
            if (any(greaterThan(error * error, 18.01 * max(covariance.xz, vec2(0.0)) + 1e-8))) continue;
            mat2 frame = photonFootprintShape(lattice, covariance);
            float det = determinant(frame);
            if (!validPhotonArea(abs(det))) continue;
            float inverseDet = 1.0 / det;
            vec2 w = quadraticSpline((photonAdjugate(frame) * error) * inverseDet);
            float kernel = w.x * w.y * (2.0 * spacing * spacing * abs(inverseDet));
            if (kernel <= 0.0) continue;
            if (front && !causticReceiver(point, vec3(0.0, 0.0, -1.0))) continue;
            if (occlusion && photonOccluded(start, ray, point, distance, reflected)) continue;

            vec3 raw = vec3(-sampleState.x, 1.0, -sampleState.y);
            float cosine = max(dot(raw, SUN_DIRECTION), 0.0);
            float fresnel = repoFresnel(cosine * inversesqrt(dot(raw, raw)), 1.0, WATER_IOR);
            float energy = cosine * (reflected ? fresnel : 1.0 - fresnel);
            vec3 incident = reflected ? KEY_RADIANCE : repoAbsorb(KEY_RADIANCE, distance);
            light += incident * photonTransmission(coord, sampleState.zw) * (kernel * energy);
        }
    }
    return light;
}

vec3 gatherWindowReflection(vec3 receiver, int slot, ivec2 size, int tile, int firstRow, bool spansReady) {
    vec3 planar = photonRay(vec2(0.0), true);
    vec2 source = receiver.xz - planar.xz * (receiver.y / planar.y);
    ivec2 center = ivec2(floor(source * float(WINDOW_PHOTON_GRID)));
    ivec2 radius = ivec2(64, 36);
    int firstZ = max(center.y - radius.y, WINDOW_PHOTON_FIRST_Z);
    int lastZ = min(center.y + radius.y, WINDOW_PHOTON_LAST_Z - 1);
    int minX = max(center.x - radius.x, -WINDOW_PHOTON_HALF_X);
    int maxX = min(center.x + radius.x, WINDOW_PHOTON_HALF_X - 1);
    vec2 target = receiverUv(receiver, slot);
    float signSlot = slot == 0 ? 1.0 : -1.0;
    vec3 light = vec3(0.0);
    for (int z = firstZ; z <= lastZ; ++z) {
        int lo = minX;
        int hi = maxX;
        if (spansReady) {
            vec4 span = causticSourceSpan((float(z) + 0.5) * WINDOW_PHOTON_SPACING, size, tile);
            if (span.w == 1.0) {
                lo = max(lo, int(ceil(span.x * float(WINDOW_PHOTON_GRID) - 0.5)));
                hi = min(hi, int(floor(span.y * float(WINDOW_PHOTON_GRID) - 0.5)));
            }
        }
        int firstX = lo + ((lo ^ z) & 1);
        if (firstX > hi) continue;
        int start = (z - WINDOW_PHOTON_FIRST_Z) * WINDOW_PHOTON_HALF_X + (firstX + WINDOW_PHOTON_HALF_X) / 2;
        ivec2 address = ivec2(start % size.x, firstRow + start / size.x);
        for (int x = firstX; x <= hi; x += 2) {
            vec4 photon = texelFetch(iChannel0, address, 0);
            ++address.x;
            if (address.x == size.x) {
                address.x = 0;
                ++address.y;
            }
            if (signSlot * photon.x <= 0.0 || !(photon.z > 0.0)) continue;
            vec2 centerAt = vec2(abs(photon.x), photon.y);
            vec2 error = target - centerAt;
            if (max(abs(error.x), abs(error.y)) >= 0.60) continue;
            mat2 inverseFrame = unpackPhotonFootprint(photon.zw);
            vec2 w = quadraticSpline(inverseFrame * error);
            if (w.x * w.y <= 0.0) continue;
            float area = 2.0 * WINDOW_PHOTON_SPACING * WINDOW_PHOTON_SPACING;
            float kernel = w.x * w.y * area * abs(determinant(inverseFrame));
            vec2 xz = (vec2(x, z) + 0.5) * WINDOW_PHOTON_SPACING;
            vec3 endpoint = slot == 0 ? vec3(6.5, centerAt) : vec3(centerAt.x, 5.0, centerAt.y);
            vec3 ray = normalize(endpoint - vec3(xz.x, 0.002, xz.y));
            vec3 n = normalize(ray + SUN_DIRECTION);
            float cosine = max(dot(n, SUN_DIRECTION), 0.0);
            float energy = cosine / max(n.y, 0.1) * repoFresnel(cosine, 1.0, WATER_IOR);
            vec2 coord = waterAtlasCoord(xz, tile);
            vec2 illumination = repoAtlasSample(iChannel0, coord, size, repoHardwareLinear).zw;
            light += KEY_RADIANCE * photonTransmission(coord, illumination) * (kernel * energy);
        }
    }
    return light;
}

vec3 gatherShallowPhotons(vec3 receiver, int width, int firstRow) {
    vec3 planar = photonRay(vec2(0.0), false);
    vec2 origin = receiver.xz - planar.xz * ((receiver.y + 0.002) / planar.y);
    ivec2 center = ivec2(floor(origin * float(SHALLOW_GRID)));
    vec3 light = vec3(0.0);
    const int radius = 8;
    const float eta = 1.0 / WATER_IOR;
    int firstZ = max(center.y - radius, SHALLOW_FIRST_Z);
    int lastZ = min(center.y + radius, SHALLOW_LAST_Z - 1);
    int minX = max(center.x - radius, -SHALLOW_HALF_X);
    int lastX = min(center.x + radius, SHALLOW_HALF_X - 1);
    for (int z = firstZ; z <= lastZ; ++z) {
        int firstX = minX + ((minX ^ z ^ 1) & 1);
        int start = (z - SHALLOW_FIRST_Z) * SHALLOW_HALF_X + (firstX + SHALLOW_HALF_X) / 2;
        ivec2 address = ivec2(start % width, firstRow + start / width);
        for (int x = firstX; x <= lastX; x += 2) {
            vec4 photon = texelFetch(iChannel0, address, 0);
            ++address.x;
            if (address.x == width) {
                address.x = 0;
                ++address.y;
            }
            if (!(photon.z > 0.0)) continue;
            vec2 error = receiver.xz - photon.xy;
            if (max(abs(error.x), abs(error.y)) >= 0.14) continue;
            mat2 inverseFrame = unpackPhotonFootprint(photon.zw);
            vec2 w = quadraticSpline(inverseFrame * error);
            if (w.x * w.y <= 0.0) continue;
            float kernel = w.x * w.y * 2.0 * SHALLOW_SPACING * SHALLOW_SPACING * abs(determinant(inverseFrame));
            vec2 source = (vec2(x, z) + 0.5) * SHALLOW_SPACING;
            vec2 delta = photon.xy - source;
            float distance = length(vec3(delta.x, -0.998, delta.y));
            vec3 outgoing = vec3(delta.x, -0.998, delta.y) / distance;
            vec3 n = normalize(-eta * SUN_DIRECTION - outgoing);
            if (!(n.y > 0.0)) continue;
            float cosine = max(dot(n, SUN_DIRECTION), 0.0);
            float fresnel = repoFresnel(cosine, 1.0, WATER_IOR);
            float energy = cosine / n.y * (1.0 - fresnel);
            light += repoAbsorb(KEY_RADIANCE, distance) * (energy * kernel);
        }
    }
    return light;
}

bool causticReceiver(vec3 point, vec3 normal) {
    vec3 world = galleryWorld(point);
    vec3 n = vec3(-normal.x, normal.yz);
    ivec3 inside = ivec3(floor(world - n * 0.002));
    ivec3 outside = ivec3(floor(world + n * 0.002));
    ivec2 offset = voxelAtlasOrigin(textureSize(iChannel0, 0));
    if (!opaqueAt(iChannel0, offset, inside) || opaqueAt(iChannel0, offset, outside)) return false;
    int id = repoPoolSolidId(inside);
    return !repoPoolIsGlass(id) && !repoPoolIsLight(id);
}

uvec4 repoAdaptUnpackChroma(uvec4 words) {
    return uvec4(
        (words.y >> 13u) | ((words.z & 127u) << 11u),
        (words.z >> 7u) | ((words.w & 1u) << 17u),
        words.w >> 1u,
        words.x >> 15u
    );
}

vec4 repoAdaptHistogram(int pair, int sampleY) {
    uvec2 count = uvec2(0u);
    uvec2 moment = uvec2(0u);
    uvec2 bins = uint(2 * pair) + uvec2(0u, 1u);
    for (int y = 0; y < ADAPT_SAMPLES; ++y) {
        for (int x = 0; x < ADAPT_SAMPLES; ++x) {
            uvec2 data = uvec2(texelFetch(iChannel0, ivec2(x, sampleY + y), 0).xy);
            uvec2 weight = uvec2(equal(uvec2(data.x & 63u), bins)) * ((data.x >> 6u) & 511u);
            count += weight;
            moment += (data.y & 8191u) * weight;
        }
    }
    return vec4(float(count.x), float(moment.x), float(count.y), float(moment.y));
}

vec4 repoAdaptChroma(int chunk, int sampleY) {
    uvec4 sum = uvec4(0u);
    for (int index = 0; index < 8; ++index) {
        int laneIndex = 8 * chunk + index;
        ivec2 p = ivec2(laneIndex % 16, sampleY + laneIndex / 16);
        uvec4 lane = repoAdaptUnpackChroma(uvec4(texelFetch(iChannel0, p, 0)));
        lane += repoAdaptUnpackChroma(uvec4(texelFetch(iChannel0, p + ivec2(16, 0), 0)));
        lane += repoAdaptUnpackChroma(uvec4(texelFetch(iChannel0, p + ivec2(0, 16), 0)));
        lane += repoAdaptUnpackChroma(uvec4(texelFetch(iChannel0, p + ivec2(16, 16), 0)));
        if (lane.w != 0u) sum += lane;
    }
    return vec4(sum);
}

bool repoAdaptReduce(ivec2 pixel, ivec2 size, out vec4 color) {
    if (pixel.y != size.y - 1 || pixel.x >= ADAPT_DISPLAY_X + 3 || !repoAdaptFits(size)) return false;
    int slot = pixel.x - ADAPT_DISPLAY_X;
    if (slot >= 0) {
        vec4 state = repoAdaptValidState(texelFetch(iChannel0, ivec2(ADAPT_STATE_X, pixel.y), 0));
        mat3 matrix = repoAdaptDisplayMatrix(state);
        float opacity = slot == 2 ? repoStartupState(iChannel1, size).w : 0.0;
        color = vec4(matrix[slot], slot == 0 ? 1.0 - repoAdaptPhotopic(state.x) : slot == 1 ? 0.0 : 2.0 - opacity);
    } else {
        int sampleY = size.y - ADAPT_ROWS;
        if (texelFetch(iChannel0, REPO_ATLAS_STATE, 0).a < 2.0) color = vec4(0.0);
        else if (pixel.x >= ADAPT_BINS / 2) color = repoAdaptChroma(pixel.x - ADAPT_BINS / 2, sampleY);
        else color = repoAdaptHistogram(pixel.x, sampleY);
    }
    return true;
}

const float CLOUD_BOTTOM = 3000.0;
const float CLOUD_TOP = 5000.0;
const float CLOUD_NOISE_SCALE = 0.000512;
const float CLOUD_COVER = 0.35;

vec2 repoCloudSegment(vec3 p, vec3 dir) {
    float radiusSquared = dot(p, p);
    float b = dot(p, dir) + REPO_ATMOS_RADIUS * dir.y;
    float topOffset = radiusSquared + 2.0 * REPO_ATMOS_RADIUS * (p.y - CLOUD_TOP) - CLOUD_TOP * CLOUD_TOP;
    vec2 top = repoAtmosSphereRoots(b, topOffset);
    if (top.y <= 0.0) return vec2(0.0);
    float bottomOffset = radiusSquared + 2.0 * REPO_ATMOS_RADIUS * (p.y - CLOUD_BOTTOM) - CLOUD_BOTTOM * CLOUD_BOTTOM;
    vec2 bottom = repoAtmosSphereRoots(b, bottomOffset);
    float enter = top.x > 0.0 ? top.x : max(0.0, bottom.y);
    float end = bottom.x > 0.0 ? bottom.x : top.y;
    if (bottomOffset >= 0.0 && topOffset <= 0.0) enter = 0.0;
    return vec2(enter, end);
}

float repoCloudNoiseByte(uint index, uint seed) {
    return float(repoMix32(seed + (index + 1u) * 0x9e3779b1u) >> 24u) / 255.0;
}

float repoCloudVolumeByte(ivec3 p) {
    ivec3 at = p & 31;
    return repoCloudNoiseByte(uint(at.x + at.y * 32 + at.z * 1024), 0x831c2d91u);
}

float repoCloudVolumeNoise(vec3 p, float width) {
    if (width >= 1.5) return 0.5;
    ivec3 at = ivec3(floor(p));
    vec3 f = fract(p);
    f *= f * (3.0 - 2.0 * f);
    vec4 lower = vec4(
        repoCloudVolumeByte(at),
        repoCloudVolumeByte(at + ivec3(1, 0, 0)),
        repoCloudVolumeByte(at + ivec3(0, 1, 0)),
        repoCloudVolumeByte(at + ivec3(1, 1, 0)));
    vec4 upper = vec4(
        repoCloudVolumeByte(at + ivec3(0, 0, 1)),
        repoCloudVolumeByte(at + ivec3(1, 0, 1)),
        repoCloudVolumeByte(at + ivec3(0, 1, 1)),
        repoCloudVolumeByte(at + ivec3(1, 1, 1)));
    vec4 z = mix(lower, upper, f.z);
    vec2 y = mix(z.xy, z.zw, f.y);
    return mix(mix(y.x, y.y, f.x), 0.5, smoothstep(0.65, 1.5, width));
}

float repoCloudWeather(vec2 p) {
    vec2 sampleAt = p * (256.0 * 0.002) - 0.5;
    ivec2 at = ivec2(floor(sampleAt));
    ivec2 a = at & 255;
    ivec2 b = (at + 1) & 255;
    vec2 f = fract(sampleAt);
    const uint seed = 0x27012b4eu;
    float lo = mix(repoCloudNoiseByte(uint(a.x + a.y * 256), seed),
        repoCloudNoiseByte(uint(b.x + a.y * 256), seed), f.x);
    float hi = mix(repoCloudNoiseByte(uint(a.x + b.y * 256), seed),
        repoCloudNoiseByte(uint(b.x + b.y * 256), seed), f.x);
    return mix(lo, hi, f.y);
}

float repoCloudDensity(vec3 p, float footprint) {
    float r = REPO_ATMOS_RADIUS;
    float d = dot(p, p) + 2.0 * r * p.y;
    float altitude = d / (sqrt(r * r + d) + r);
    float y = (altitude - CLOUD_BOTTOM) / (CLOUD_TOP - CLOUD_BOTTOM);
    if (y <= 0.0 || y >= 1.0) return 0.0;
    float edge = 2.0 * y - 1.0;
    float base = 2.0 * CLOUD_COVER - 1.0 - (1.0 - edge * edge) * 0.24 - y * y * sqrt(y);
    if (base + 1.149 <= 0.0) return 0.0;
    vec3 q = p * CLOUD_NOISE_SCALE + vec3(4.0, 0.0, 8.0) + SKY_WIND;
    float width = footprint * CLOUD_NOISE_SCALE;
    float coarse = repoCloudVolumeNoise(q, width);
    float possible = 0.85 * (0.5 + (0.8 * coarse + 0.2 - 0.5) * 1.35) + 0.15 + base;
    if (possible <= 0.0) return 0.0;
    float fractal = 0.516129 * repoCloudVolumeNoise(q * 2.0, width * 2.0)
        + 0.258065 * repoCloudVolumeNoise(q * 4.0 + vec3(7.0, 3.0, 5.0), width * 4.0)
        + 0.129032 * repoCloudVolumeNoise(q * 8.0 + vec3(21.0, 9.0, 15.0), width * 8.0)
        + 0.048387;
    float cloudShape = 0.5 + (mix(coarse, fractal, 0.2) - 0.5) * 1.35;
    float weather = repoCloudWeather(p.xz * 0.001 + vec2(4.0, 8.0) + SKY_WIND.xz * (0.001 / CLOUD_NOISE_SCALE));
    float density = clamp(mix(cloudShape, weather, 0.15) + base, 0.0, 1.0);
    if (density <= 0.0) return 0.0;
    float erosion = 0.5 + (repoCloudVolumeNoise(q * 8.0 - SKY_WIND * 2.0, width * 8.0) - 0.5) * 0.55;
    float cutoff = (1.0 - erosion) * 0.3;
    density = max(0.0, (density - cutoff) / (1.0 - cutoff));
    if (density <= 0.0) return 0.0;
    float fine = repoCloudVolumeNoise(q * 40.0 + SKY_WIND, width * 40.0);
    cutoff = (1.0 - fine) * 0.1;
    density = max(0.0, (density - cutoff) / (1.0 - cutoff)) * smoothstep(0.0, 0.75, y);
    return density * density;
}

vec2 repoCloudLight(vec3 p, vec2 phase, float density, float width, int samples) {
    vec3 light = SUN_WORLD_DIRECTION;
    float end = min(3000.0, repoCloudSegment(p, light).y);
    float up = max(0.0, repoAtmosSphere(p, vec3(0.0, 1.0, 0.0), CLOUD_TOP).y);
    float direct = 0.0;
    float ambient = 0.0;
    float lo = 0.0;
    for (int j = 0; j < samples + 2; ++j) {
        vec3 at;
        float footprint;
        float weight;
        if (j < samples) {
            float hi = float(j + 1) / float(samples);
            hi = hi * hi;
            weight = (hi - lo) * end;
            at = p + light * ((lo + hi) * 0.5 * end);
            footprint = max(width, weight * 0.1);
            lo = hi;
        } else {
            bool low = j == samples;
            at = p + vec3(0.0, up * (low ? 0.125 : 0.625), 0.0);
            footprint = max(width, up * (low ? 0.025 : 0.075));
            weight = (low ? 0.25 : 0.75) * up;
        }
        float optical = repoCloudDensity(at, footprint) * weight;
        if (j < samples) direct += optical;
        else ambient += optical;
    }
    float single = exp(-direct) * phase.x;
    float multi = exp(-direct * 0.05) * phase.y * (1.0 - exp(-density * 600.0));
    return vec2(single + multi, (exp(-ambient) + exp(-ambient * 0.05)) * 0.5);
}

vec4 repoSkyBakeCloud(vec2 uv, bool preview) {
    float yaw = uv.x * TAU;
    float pitch = SKY_PITCH_MIN + uv.y * (SKY_CLOUD_FRACTION * SKY_PITCH_SPAN);
    vec3 direction = vec3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch));
    vec3 origin = SKY_ATMOS_ORIGIN;
    vec2 segment = repoCloudSegment(origin, direction);
    float planet = repoAtmosSphere(origin, direction, 0.0).x;
    float end = planet > 0.0 ? min(planet, segment.y) : segment.y;
    float reach = end - segment.x;
    if (reach <= 0.0) return vec4(0.0);
    vec3 up = vec3(0.0, 1.0, 0.0);
    vec3 mid = origin + direction * (segment.x + reach * 0.5);
    vec3 ambient = repoCoverAtmosRadiance(repoAtmosSkyPath(mid, up), up);
    float mu = dot(direction, SUN_WORLD_DIRECTION);
    vec2 phase = vec2(repoAtmosPhaseM(mu, 0.85), repoAtmosPhaseR(mu));
    vec3 light = vec3(0.0);
    float transmission = 1.0;
    float distance = 0.0;
    float previous = 0.0;
    int count = preview ? 12 : 32;
    float invCount = 0.5 / float(count);
    const float cone = 0.0022254;
    for (int j = 0; j < count; ++j) {
        vec2 fraction = vec2(2 * j + 1, 2 * j + 2) * invCount;
        vec2 limit = fraction * (0.25 + 0.75 * fraction);
        vec2 lo = vec2(previous, limit.x);
        previous = limit.y;
        vec2 stepLength = (limit - lo) * reach;
        vec2 t = segment.x + (lo + limit) * (reach * 0.5);
        vec2 width = max(t * cone, stepLength * 0.1);
        vec2 density;
        for (int k = 0; k < 2; ++k) density[k] = repoCloudDensity(origin + direction * t[k], width[k]);
        vec2 atten = exp(-density * stepLength);
        vec2 weight = transmission * vec2(1.0 - atten.x, atten.x * (1.0 - atten.y));
        float sum = weight.x + weight.y;
        transmission *= atten.x * atten.y;
        if (sum > 0.0) {
            float weighted = dot(t, weight);
            vec2 lit = repoCloudLight(origin + direction * (weighted / sum), phase,
                dot(density, weight) / sum, max(width.x, width.y), preview ? 3 : 6);
            light += (KEY_RADIANCE * lit.x + ambient * (2.0 * lit.y)) * sum;
            distance += weighted;
        }
        if (transmission < 1e-5) break;
    }
    float opacity = 1.0 - transmission;
    if (opacity <= 0.0) return vec4(0.0);
    RepoAtmosPath clear = repoAtmosSkyPath(origin, direction);
    RepoAtmosPath aerial = RepoAtmosPath(min(distance * (7.5 / opacity), clear.depth), clear.density);
    float r = aerial.density * aerial.density;
    float a = 1.0 - origin.y / REPO_ATMOS_HEIGHT;
    vec3 extinction = (REPO_ATMOS_RAYLEIGH * r + REPO_ATMOS_MIE * r * r * aerial.density
        + REPO_ATMOS_OZONE * r * 1.5) * (a * a * a * a * 0.25);
    float d = aerial.depth * 4.5e-6;
    float d4 = d * d * d * d;
    vec3 aerialTransmission = exp(-(aerial.depth + d4 * d4) * extinction);
    vec3 delta = light * aerialTransmission + opacity *
        (repoCoverAtmosRadiance(aerial, direction) - repoCoverAtmosRadiance(clear, direction));
    return vec4(delta, opacity);
}

bool repoSkyAtlasBake(ivec2 at, ivec2 size, int tile, int side, out vec4 color) {
    int row = skyAtlasRow(tile, side);
    bool marker = all(equal(at, REPO_ATLAS_STATE));
    if (!marker && at.y < row) return false;
    vec4 state = texelFetch(iChannel1, REPO_ATLAS_STATE, 0);
    bool valid = iFrame > 0 && all(equal(state.xy, vec2(size)));
    if (valid && state.w < 0.0) {
        if (!marker || float(iFrame) != -state.w) discard;
        color = state;
        return true;
    }
    if (valid && state.z > 0.0 && state.z == state.w) {
        if (!marker) discard;
        color = vec4(state.xyz, -float(iFrame + 1));
        return true;
    }
    ivec2 preview = skyPreviewSize(size, row);
    if (preview.x == 0) {
        if (!marker) discard;
        color = vec4(vec2(size), 0.0, -float(iFrame + 1));
        return true;
    }
    ivec2 high = skyHighSize(size, row, preview);
    int previewCount = preview.x * preview.y;
    int count = previewCount + high.x * high.y;
    int previous = 0;
    int mirrored = 0;
    if (valid && state.w >= 0.0 && state.z >= state.w && state.z <= float(count)) {
        previous = int(state.z);
        mirrored = int(state.w);
    }
    int budget = int(clamp(64.0 / max(iTimeDelta, 0.016), 256.0, 4096.0));
    int upcoming = min(previous < previewCount ? previewCount : count, previous + budget);
    if (marker) {
        if (previous == count && mirrored == count) discard;
        color = vec4(vec2(size), float(upcoming), float(previous));
        return true;
    }
    if (mirrored == count) discard;
    bool low = at.y < row + preview.y;
    ivec2 extent = low ? preview : high;
    ivec2 local = at - ivec2(0, row + (low ? 0 : preview.y));
    if (any(greaterThanEqual(local, extent))) discard;
    int index = local.x + local.y * extent.x + (low ? 0 : previewCount);
    if (index < mirrored || index >= upcoming) discard;
    if (index < previous) color = texelFetch(iChannel1, at, 0);
    else color = repoSkyBakeCloud((vec2(local) + 0.5) / vec2(extent), low);
    return true;
}

vec4 repoAdvanceStartup(ivec2 size, vec4 prior) {
    if (prior.z > REPO_STARTUP_LIVE) {
        if (float(iFrame) != prior.z - REPO_STARTUP_LIVE) discard;
        return prior;
    }
    if (prior.z == REPO_STARTUP_LIVE) return vec4(vec2(size), REPO_STARTUP_LIVE + float(iFrame + 1), 0.0);
    if (prior.z == 0.0) {
        ivec2 voxel = voxelAtlasOrigin(size);
        if (!voxelAtlasFits(size, voxel)) return vec4(vec2(size), REPO_STARTUP_LIVE, 0.0);
        bool gi = any(greaterThan(nativeGiStorage(giAtlasAvailable(size)), ivec2(0)));
        int phase = gi ? GI_PUBLISH + 1 : 10;
        vec4 geometry = texelFetch(iChannel0, REPO_ATLAS_STATE, 0);
        bool ready = all(equal(geometry.xy, vec2(size))) && geometry.a >= float(phase);
        int tile = waterAtlasTile(size);
        int row = skyAtlasRow(tile, sideCausticTile(size, tile));
        ivec2 preview = skyPreviewSize(size, row);
        ivec2 high = skyHighSize(size, row, preview);
        int total = preview.x * preview.y + high.x * high.y;
        vec4 sky = texelFetch(iChannel1, REPO_ATLAS_STATE, 0);
        ready = ready && (total == 0 || (all(equal(sky.xy, vec2(size))) && sky.z == float(total) && sky.w < 0.0));
        return vec4(vec2(size), float(ready), 1.0);
    }
    if (prior.z < REPO_STARTUP_WARM_FRAMES) return vec4(vec2(size), prior.z + 1.0, 1.0);
    float dt = iTimeDelta > 0.0 ? min(iTimeDelta, 0.1) : 1.0 / 60.0;
    float opacity = max(0.0, prior.w - dt * 3.125);
    return vec4(vec2(size), opacity > 0.0 ? REPO_STARTUP_LIVE - 1.0 : REPO_STARTUP_LIVE, opacity);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 size = ivec2(iResolution.xy);
    ivec2 at = ivec2(fragCoord);
    if (at.y == 0 && at.x < POOL_CONTROL_TEXELS) {
        vec4 startup = repoStartupState(iChannel1, size);
        if (iFrame == 0 && size.x > REPO_STARTUP_STATE.x) startup.z = 0.0;
        if (startup.z < REPO_STARTUP_LIVE) {
            fragColor = repoLockedControlFrame(at.x, startup.z > 0.0);
            return;
        }
        bool geometryFits = size.x > REPO_ATLAS_STATE.x && voxelAtlasFits(size, voxelAtlasOrigin(size));
        bool atlasReady = geometryFits && texelFetch(iChannel0, REPO_ATLAS_STATE, 0).a > 0.0;
        fragColor = repoControlFrame(at.x, atlasReady);
        return;
    }
    if (all(equal(at, REPO_STARTUP_STATE))) {
        vec4 prior = iFrame > 0 ? repoStartupState(iChannel1, size) : vec4(vec2(size), 0.0, 1.0);
        fragColor = repoAdvanceStartup(size, prior);
        return;
    }
    if (repoAdaptReduce(at, size, fragColor)) return;
    int tile = waterAtlasTile(size);
    int side = sideCausticTile(size, tile);
    if (repoSkyAtlasBake(at, size, tile, side, fragColor)) return;
    if (tile < 4) discard;
    vec4 eye = texelFetch(iChannel1, ivec2(0), 0);
    if (eye.w < 0.0) {
        discard;
        return;
    }
    vec4 state = texelFetch(iChannel0, REPO_ATLAS_STATE, 0);
    if (state.a < 1.0) {
        fragColor = vec4(0.0);
        return;
    }
    repoHardwareLinear = state.z > 0.0;
    bool spansReady = state.a >= float(CAUSTIC_SPAN_READY);
    vec3 point;
    vec3 normal;
    int axis;
    bool reflected;
    vec2 range = vec2(START, START + BAY * float(WATER_SHEETS));
    vec2 variance = vec2(0.0);
    int windowRow = -1;
    float shallow = 0.0;
    vec3 photonRows = texelFetch(iChannel0, size - ivec2(4, 1), 0).xyz;
    if (at.x < WATER_COLUMNS * tile) {
        ivec2 waterPixel = at - ivec2(0, WATER_ATLAS_Y);
        ivec2 index = waterPixel / tile;
        int sheet = index.x + WATER_COLUMNS * index.y;
        if (waterPixel.y < 0 || sheet >= WATER_SHEETS) discard;
        vec2 xz = waterAtlasWorld(sheet, waterPixel - index * tile, tile);
        float floor = xz.y >= 37.0 ? -3.0 : -1.0;
        point = vec3(xz.x, floor, xz.y);
        normal = vec3(0.0, 1.0, 0.0);
        axis = 1;
        reflected = false;
        shallow = photonRows.x >= 0.0 && photonRows.y > 0.5 && floor > -1.002 ? smoothstep(12.25, 12.65, xz.y) : 0.0;
    } else {
        if (side < 4) discard;
        at.x -= WATER_COLUMNS * tile;
        ivec2 coord = at / side;
        if (coord.y == CAUSTIC_SIDE_COUNT && coord.x < 2 && frontCausticFits(size, side)) {
            vec2 f = (vec2(at - coord * side) - 0.5) / float(side - 2);
            point = vec3(FRONT_CAUSTIC_ORIGIN + FRONT_CAUSTIC_EXTENT * f, FRONT_CAUSTIC_Z[coord.x]);
            normal = vec3(0.0, 0.0, -1.0);
            axis = 2;
            reflected = true;
        } else if (coord.y == CAUSTIC_SIDE_COUNT && coord.x >= 2 &&
            coord.x < 2 + EXTENDED_CAUSTIC_WIDE_COUNT && extendedCausticFits(size, side, tile)) {
            ivec2 pixel = ivec2(fragCoord);
            ivec2 local = pixel - frontCausticOrigin(2, side, tile);
            int height = extendedCausticRect(0, side, tile).w;
            int frontWidth = extendedCausticRect(EXTENDED_CAUSTIC_WIDE_COUNT, side, tile).z;
            int slot = local.y < height ? local.x / side : EXTENDED_CAUSTIC_WIDE_COUNT + local.x / frontWidth;
            if (slot >= EXTENDED_CAUSTIC_WIDE_COUNT + EXTENDED_CAUSTIC_NARROW_COUNT) discard;
            ivec4 rect = extendedCausticRect(slot, side, tile);
            ExtendedCausticPlane plane = EXTENDED_CAUSTIC_PLANES[slot];
            vec2 f = (vec2(pixel - rect.xy) - 0.5) / vec2(rect.zw - 2);
            point = extendedCausticPoint(f, plane);
            normal = vec3(0.0);
            normal[plane.axis] = -1.0;
            axis = plane.axis;
            reflected = slot != 5 && slot != 13;
            range = slot < 2 || slot == 5 ? vec2(WINDOW_Z_MIN - 0.15, WINDOW_WATER_Z_MAX)
                : plane.axis == 2 ? vec2(plane.position - 3.25, plane.position + 0.3)
                : vec2(plane.low.x - 3.25, plane.high.x + 0.3);
            vec2 texel = (plane.high.yx - plane.low.yx) / vec2(rect.wz - 2);
            variance = texel * texel / 12.0 + 0.0085 * 0.0085;
            windowRow = slot < 2 ? int(photonRows.z) : -1;
        } else {
            if (coord.x >= CAUSTIC_SIDE_COLUMNS || coord.y >= CAUSTIC_SIDE_COUNT) discard;
            vec2 f = (vec2(at - coord * side) - 0.5) / float(side - 2);
            float z = CAUSTIC_SIDE_START + CAUSTIC_SIDE_SEGMENT * (float(coord.x) + f.y);
            if (coord.y < 3) {
                float x = coord.y == 0 ? 2.5 : (coord.y == 1 ? 6.5 : 1.5);
                point = vec3(x, coord.y == 2 ? f.x * 3.0 - 3.0 : f.x * 5.0, z);
            } else {
                point = vec3(1.5 + 5.0 * f.x, coord.y == 3 ? 3.0 : 5.0, z);
            }
            normal = coord.y < 3 ? vec3(-1.0, 0.0, 0.0) : vec3(0.0, -1.0, 0.0);
            axis = coord.y < 3 ? 0 : 1;
            reflected = coord.y != 2;
        }
    }
    bool cacheSide = reflected && windowRow < 16 && state.a >= 3.0 && iTime >= 0.0 && iFrame > 0 &&
        repoCheckerboardFits(size) && waterAt(iChannel0, eye.w > 0.5 ? eye.xyz : SPAWN_EYE) &&
        all(equal(textureSize(iChannel1, 0), size));
    float stamp = iTime + 2.0;
    if (cacheSide) {
        int band = ivec2(fragCoord).y / 8;
        bool defer = iTimeDelta <= 0.022 ? band % 3 != iFrame % 3 : ((band ^ iFrame) & 1) != 0;
        if (defer) {
            vec4 old = texelFetch(iChannel1, ivec2(fragCoord), 0);
            float age = stamp - old.a;
            if (old.a >= 2.0 && age >= 0.0 && age <= 0.05) {
                fragColor = old;
                return;
            }
        }
    }
    vec3 radiance = vec3(0.0);
    if (causticReceiver(point, normal)) {
        if (windowRow >= 16) radiance = gatherWindowReflection(point, axis, size, tile, windowRow, spansReady);
        else if (shallow < 1.0) radiance = gatherPhotonsInRange(point, axis, reflected, size, tile, spansReady, range, variance);
        if (shallow > 0.0) radiance = mix(radiance, gatherShallowPhotons(point, size.x, int(photonRows.x)), shallow);
    }
    fragColor = vec4(radiance, cacheSide ? stamp : 1.0);
}
