// SPDX-FileCopyrightText: 2026 HK-SHAO
// SPDX-License-Identifier: GPL-3.0-only

precision highp float;
precision highp int;

const int CAROL_PERIOD = 60;
const float CAROL_LEVEL = 0.94;
const float CAROL_TAU = 6.283185307179586;
const uint CAROL_PLUCK_STREAM = 0x9e3779b8u;

// We Wish You a Merry Christmas, traditional. Score from the VOXPOOL Music Box edition.
struct CarolNote {
    int onset;
    int damp;
    int voice;
    int velocity;
};

struct CarolVoice {
    int pitch;
    vec4 reflection;
};

const CarolNote CAROL[184] = CarolNote[](
    CarolNote(750, 60150, 14, 74), CarolNote(6150, -1, 3, 39), CarolNote(6150, 11550, 17, 83), CarolNote(11550, 16950, 17, 71),
    CarolNote(14250, 38550, 18, 74), CarolNote(16950, 54750, 8, 32), CarolNote(16950, 52050, 17, 72), CarolNote(19650, 54750, 16, 67),
    CarolNote(22350, -1, 6, 39), CarolNote(22350, 27750, 15, 81), CarolNote(27750, 81750, 10, 32), CarolNote(27750, 33150, 15, 71),
    CarolNote(33150, 92550, 15, 70), CarolNote(38550, 103350, 4, 38), CarolNote(38550, 43950, 18, 84), CarolNote(43950, 49350, 18, 71),
    CarolNote(46650, 70950, 19, 75), CarolNote(49350, -1, 7, 28), CarolNote(49350, 84450, 18, 72), CarolNote(52050, 87150, 17, 67),
    CarolNote(54750, 108750, 8, 41), CarolNote(54750, 114150, 16, 81), CarolNote(60150, -1, 11, 32), CarolNote(60150, 65550, 14, 71),
    CarolNote(65550, 97950, 14, 69), CarolNote(70950, 92550, 5, 38), CarolNote(70950, 76350, 19, 85), CarolNote(76350, 81750, 19, 72),
    CarolNote(79050, -1, 20, 76), CarolNote(81750, -1, 10, 28), CarolNote(81750, -1, 19, 72), CarolNote(84450, 108750, 18, 70),
    CarolNote(87150, 168150, 1, 38), CarolNote(87150, 119550, 17, 83), CarolNote(92550, -1, 5, 32), CarolNote(92550, 103350, 15, 72),
    CarolNote(97950, 100650, 14, 64), CarolNote(100650, 130350, 14, 66), CarolNote(103350, 184350, 4, 38), CarolNote(103350, -1, 15, 80),
    CarolNote(108750, 135750, 8, 36), CarolNote(108750, -1, 18, 83), CarolNote(114150, -1, 13, 27), CarolNote(114150, 151950, 16, 74),
    CarolNote(119550, -1, 3, 46), CarolNote(119550, 135750, 17, 85), CarolNote(124950, 146550, 12, 32), CarolNote(130350, 184350, 14, 67),
    CarolNote(135750, 189750, 8, 36), CarolNote(135750, 141150, 17, 79), CarolNote(141150, 146550, 17, 72), CarolNote(146550, 178950, 12, 30),
    CarolNote(146550, 168150, 17, 70), CarolNote(151950, -1, 2, 38), CarolNote(151950, 162750, 16, 80), CarolNote(157350, -1, 11, 29),
    CarolNote(162750, 173550, 16, 69), CarolNote(168150, -1, 1, 38), CarolNote(168150, 211350, 17, 80), CarolNote(173550, -1, 16, 74),
    CarolNote(178950, -1, 12, 30), CarolNote(178950, 232950, 15, 70), CarolNote(184350, 232950, 4, 37), CarolNote(184350, 222150, 14, 79),
    CarolNote(189750, 211350, 8, 30), CarolNote(195150, 205950, 18, 71), CarolNote(200550, -1, 5, 36), CarolNote(200550, -1, 19, 83),
    CarolNote(205950, 208650, 18, 71), CarolNote(208650, 238350, 18, 69), CarolNote(211350, 216750, 8, 29), CarolNote(211350, 214050, 17, 72),
    CarolNote(214050, 249150, 17, 69), CarolNote(216750, 238350, 8, 39), CarolNote(216750, -1, 21, 81), CarolNote(222150, 293950, 10, 30),
    CarolNote(222150, 227550, 14, 74), CarolNote(227550, 230250, 14, 62), CarolNote(230250, 266950, 14, 66), CarolNote(232950, 304750, 4, 39),
    CarolNote(232950, 288550, 15, 80), CarolNote(238350, 283150, 8, 36), CarolNote(238350, 280450, 18, 83), CarolNote(243750, 299350, 13, 28),
    CarolNote(243750, 285850, 16, 75), CarolNote(249150, 272350, 3, 46), CarolNote(249150, 272350, 17, 88), CarolNote(253200, 280450, 12, 33),
    CarolNote(266950, 326350, 14, 74), CarolNote(272350, -1, 3, 42), CarolNote(272350, 277750, 17, 85), CarolNote(277750, 283150, 17, 73),
    CarolNote(280450, 347950, 12, 32), CarolNote(280450, 304750, 18, 76), CarolNote(283150, 342550, 8, 30), CarolNote(283150, 318250, 17, 75),
    CarolNote(285850, 320950, 16, 70), CarolNote(288550, -1, 6, 42), CarolNote(288550, 293950, 15, 84), CarolNote(293950, 358750, 10, 32),
    CarolNote(293950, 299350, 15, 73), CarolNote(299350, -1, 13, 28), CarolNote(299350, 358750, 15, 72), CarolNote(304750, 369550, 4, 41),
    CarolNote(304750, 310150, 18, 86), CarolNote(310150, -1, 9, 32), CarolNote(310150, 315550, 18, 73), CarolNote(312850, 337150, 19, 77),
    CarolNote(315550, -1, 7, 30), CarolNote(315550, 350650, 18, 75), CarolNote(318250, 353350, 17, 70), CarolNote(320950, -1, 0, 41),
    CarolNote(320950, 380350, 16, 84), CarolNote(326350, -1, 11, 30), CarolNote(326350, 331750, 14, 73), CarolNote(331750, 364150, 14, 71),
    CarolNote(337150, -1, 5, 39), CarolNote(337150, 342550, 19, 87), CarolNote(342550, 374950, 8, 33), CarolNote(342550, 347950, 19, 75),
    CarolNote(345250, -1, 20, 78), CarolNote(347950, 393850, 12, 30), CarolNote(347950, -1, 19, 75), CarolNote(350650, 374950, 18, 72),
    CarolNote(353350, 434350, 1, 41), CarolNote(353350, 385750, 17, 85), CarolNote(358750, -1, 10, 32), CarolNote(358750, 369550, 15, 75),
    CarolNote(364150, 366850, 14, 66), CarolNote(366850, 396550, 14, 68), CarolNote(369550, 450550, 4, 41), CarolNote(369550, -1, 15, 82),
    CarolNote(374950, 389800, 8, 36), CarolNote(374950, -1, 18, 85), CarolNote(380350, 428950, 13, 27), CarolNote(380350, 418150, 16, 76),
    CarolNote(385750, -1, 3, 46), CarolNote(385750, 401950, 17, 87), CarolNote(389800, 401950, 8, 33), CarolNote(393850, 407350, 12, 32),
    CarolNote(396550, 450550, 14, 70), CarolNote(401950, 455950, 8, 38), CarolNote(401950, 407350, 17, 81), CarolNote(407350, 445150, 12, 32),
    CarolNote(407350, 412750, 17, 75), CarolNote(412750, 434350, 17, 72), CarolNote(418150, -1, 2, 42), CarolNote(418150, 428950, 16, 82),
    CarolNote(423550, -1, 11, 32), CarolNote(428950, -1, 13, 27), CarolNote(428950, 439750, 16, 71), CarolNote(434350, -1, 1, 39),
    CarolNote(434350, 477550, 17, 82), CarolNote(439750, 472150, 10, 33), CarolNote(439750, -1, 16, 76), CarolNote(445150, 488350, 12, 30),
    CarolNote(445150, 499150, 15, 72), CarolNote(450550, 499150, 4, 39), CarolNote(450550, 488350, 14, 81), CarolNote(455950, 482950, 8, 32),
    CarolNote(461350, 472150, 18, 73), CarolNote(466750, -1, 5, 39), CarolNote(466750, -1, 19, 85), CarolNote(472150, -1, 10, 32),
    CarolNote(472150, 474850, 18, 73), CarolNote(474850, 504605, 18, 71), CarolNote(477550, 480250, 17, 75), CarolNote(480250, 516725, 17, 71),
    CarolNote(482950, 504605, 8, 42), CarolNote(482950, -1, 21, 84), CarolNote(488350, 521043, 12, 33), CarolNote(488350, 493750, 14, 76),
    CarolNote(493750, 496450, 14, 65), CarolNote(496450, -1, 14, 68), CarolNote(499150, -1, 4, 41), CarolNote(499150, -1, 15, 82),
    CarolNote(504605, 516725, 8, 37), CarolNote(504605, -1, 18, 85), CarolNote(510445, -1, 13, 28), CarolNote(510445, -1, 16, 77),
    CarolNote(516725, -1, 8, 32), CarolNote(516725, -1, 3, 47), CarolNote(516725, -1, 17, 90), CarolNote(521043, -1, 12, 32)
);

const uvec3 CAROL_BUCKETS[120] = uvec3[](
    uvec3(0u, 0x1u, 0x0u), uvec3(0u, 0x7u, 0x0u), uvec3(0u, 0x1fu, 0x0u),
    uvec3(0u, 0xfbu, 0x0u), uvec3(0u, 0x3f3u, 0x0u), uvec3(0u, 0xff3u, 0x0u),
    uvec3(0u, 0x1df3u, 0x0u), uvec3(0u, 0x75f3u, 0x0u), uvec3(0u, 0xf5e3u, 0x0u),
    uvec3(0u, 0x7b5e3u, 0x0u), uvec3(0u, 0x3f35e3u, 0x0u), uvec3(0u, 0x3f35a3u, 0x0u),
    uvec3(0u, 0xff3503u, 0x0u), uvec3(1u, 0xff9a81u, 0x0u), uvec3(1u, 0x3bf9a81u, 0x0u),
    uvec3(1u, 0xfbf1a81u, 0x0u), uvec3(1u, 0x7dbf1a81u, 0x0u), uvec3(1u, 0xf9bd1881u, 0x1u),
    uvec3(1u, 0xf9b91881u, 0x7u), uvec3(8u, 0x1ff17221u, 0x0u), uvec3(8u, 0xfff07221u, 0x0u),
    uvec3(17u, 0x1f3f839u, 0x0u), uvec3(17u, 0x7f3b831u, 0x0u), uvec3(17u, 0x1ff3b821u, 0x0u),
    uvec3(17u, 0x3ff2b821u, 0x0u), uvec3(17u, 0x3ff2b821u, 0x0u), uvec3(22u, 0x3ff95c1u, 0x0u),
    uvec3(28u, 0x3ffc57u, 0x0u), uvec3(29u, 0x3ef62bu, 0x0u), uvec3(29u, 0xeef629u, 0x0u),
    uvec3(29u, 0x3ccf629u, 0x0u), uvec3(29u, 0x7ccb629u, 0x0u), uvec3(32u, 0x1f996c5u, 0x0u),
    uvec3(32u, 0x7b996c5u, 0x0u), uvec3(34u, 0x3ea6511u, 0x0u), uvec3(34u, 0xfaa6511u, 0x0u),
    uvec3(38u, 0x3fa8651u, 0x0u), uvec3(44u, 0x1fea11u, 0x0u), uvec3(44u, 0x1fea11u, 0x0u),
    uvec3(44u, 0x3fea01u, 0x0u), uvec3(44u, 0xffea01u, 0x0u), uvec3(44u, 0x3ffea01u, 0x0u),
    uvec3(53u, 0xf6ff5u, 0x0u), uvec3(53u, 0x3b67d5u, 0x0u), uvec3(53u, 0xf967d5u, 0x0u),
    uvec3(53u, 0x1f963d5u, 0x0u), uvec3(53u, 0xf7963d1u, 0x0u), uvec3(53u, 0x3e7960d1u, 0x0u),
    uvec3(53u, 0xfe686091u, 0x0u), uvec3(57u, 0x3fe68609u, 0x0u), uvec3(57u, 0x7fe60601u, 0x0u),
    uvec3(57u, 0x7fe60601u, 0x0u), uvec3(66u, 0x3ff301u, 0x0u), uvec3(66u, 0x7ff301u, 0x0u),
    uvec3(66u, 0x1ffe301u, 0x0u), uvec3(66u, 0x3e7e201u, 0x0u), uvec3(66u, 0x3ee7e201u, 0x0u),
    uvec3(75u, 0xfe6331u, 0x0u), uvec3(75u, 0x3fe6111u, 0x0u), uvec3(79u, 0xf7e611u, 0x0u),
    uvec3(79u, 0x3d7e601u, 0x0u), uvec3(79u, 0x3d7e601u, 0x0u), uvec3(88u, 0xfebd3u, 0x0u),
    uvec3(88u, 0x7eebd3u, 0x0u), uvec3(88u, 0x1faeb53u, 0x0u), uvec3(88u, 0x7faea53u, 0x0u),
    uvec3(89u, 0x7fd7529u, 0x0u), uvec3(89u, 0x1dfd7529u, 0x0u), uvec3(89u, 0x7df97529u, 0x0u),
    uvec3(89u, 0xedf97509u, 0x3u), uvec3(89u, 0xadf97501u, 0x1fu), uvec3(89u, 0xadc97501u, 0x7fu),
    uvec3(97u, 0xffadc951u, 0x0u), uvec3(97u, 0xffa9c951u, 0x7u), uvec3(105u, 0x1f3fa9c9u, 0x0u),
    uvec3(105u, 0x1f3fa9c9u, 0x0u), uvec3(105u, 0x7f3b89c9u, 0x0u), uvec3(105u, 0xff3b8949u, 0x3u),
    uvec3(108u, 0xffe57129u, 0x0u), uvec3(108u, 0xfee55129u, 0x1u), uvec3(111u, 0xffd8aa21u, 0x0u),
    uvec3(111u, 0xf3d8a821u, 0x3u), uvec3(111u, 0x63d8a021u, 0x7u), uvec3(116u, 0xeb1ec501u, 0x0u),
    uvec3(124u, 0x1eb16c5u, 0x0u), uvec3(124u, 0x7eb16c5u, 0x0u), uvec3(124u, 0x1f6b12c5u, 0x0u),
    uvec3(130u, 0x1fd2c49u, 0x0u), uvec3(130u, 0x1fd2c41u, 0x0u), uvec3(130u, 0x7ed2c41u, 0x0u),
    uvec3(130u, 0x1fed0c41u, 0x0u), uvec3(136u, 0xffb421u, 0x0u), uvec3(136u, 0x1ffb401u, 0x0u),
    uvec3(136u, 0x7ffb401u, 0x0u), uvec3(136u, 0x3fffb401u, 0x0u), uvec3(146u, 0x1fbf6du, 0x0u),
    uvec3(146u, 0xfbbf2du, 0x0u), uvec3(146u, 0x3eb9f2du, 0x0u), uvec3(146u, 0x7eb8d2du, 0x0u),
    uvec3(146u, 0x3deb8d29u, 0x0u), uvec3(146u, 0xf9eb8121u, 0x0u), uvec3(146u, 0xf9a38021u, 0x0u),
    uvec3(151u, 0x1fcd1c01u, 0x0u), uvec3(151u, 0xffcd1c01u, 0x0u), uvec3(151u, 0xfdcc1c01u, 0x1u),
    uvec3(151u, 0xfdc41c01u, 0x1u), uvec3(161u, 0x7f7105u, 0x0u), uvec3(161u, 0x7f7105u, 0x0u),
    uvec3(161u, 0x7f7005u, 0x0u), uvec3(161u, 0x7f7005u, 0x0u), uvec3(173u, 0x7f7u, 0x0u),
    uvec3(173u, 0x7f7u, 0x0u), uvec3(173u, 0x7f7u, 0x0u), uvec3(174u, 0x3f1u, 0x0u),
    uvec3(174u, 0x3f1u, 0x0u), uvec3(174u, 0x3d1u, 0x0u), uvec3(174u, 0x2c1u, 0x0u),
    uvec3(180u, 0xbu, 0x0u), uvec3(180u, 0xbu, 0x0u), uvec3(180u, 0x3u, 0x0u)
);

const CarolVoice CAROL_VOICES[22] = CarolVoice[](
    CarolVoice(43, vec4(-0.0840313055, -0.04153617172, -0.07198279606, -0.07757483431)), CarolVoice(45, vec4(-0.001820796163, 0.06607163675, 0.08005798924, 0.05789424743)),
    CarolVoice(47, vec4(0.08723216805, -0.007307344131, 0.0643439794, -0.03316862188)), CarolVoice(48, vec4(-0.2647710117, -0.06615476243, 0.1477403132, -0.05727383439)),
    CarolVoice(50, vec4(0.07313343085, -0.2218350108, -0.03608757729, -0.02159041103)), CarolVoice(52, vec4(-0.02683874851, -0.03287446335, -0.03674150785, 0.1312212425)),
    CarolVoice(53, vec4(0.1093245007, -0.003440889826, -0.1280585369, -0.07179556459)), CarolVoice(54, vec4(0.1301666333, -0.1026097456, 0.08304054269, 0.2744244862)),
    CarolVoice(55, vec4(-0.1296465404, 0.1248894419, 0.1052330448, 0.02420090516)), CarolVoice(57, vec4(-0.06798528155, 0.2038091506, -0.088267771, 0.1925842377)),
    CarolVoice(60, vec4(0.03232846453, 0.1670757414, 0.03075924889, -0.007444434764)), CarolVoice(62, vec4(-0.01868078243, -0.02012963024, 0.08122199576, -0.02625558266)),
    CarolVoice(64, vec4(-0.05027646763, 0.0149388736, -0.03577242483, 0.03703022319)), CarolVoice(65, vec4(0.0009254643784, 0.01614614461, 0.04127104653, 0.05539959249)),
    CarolVoice(67, vec4(0.009197049972, 0.2218050796, -0.005053596554, 0.03016028172)), CarolVoice(69, vec4(-0.01548022843, 0.06558817277, 0.009741267239, 0.05999086133)),
    CarolVoice(71, vec4(0.003766732767, 0.07388038983, 0.03872168315, 0.05733059748)), CarolVoice(72, vec4(0.01274525171, -0.01923758265, -0.02812655357, -0.04034920906)),
    CarolVoice(74, vec4(0.04755979482, 0.1605207938, -0.03466494719, 0.04980295721)), CarolVoice(76, vec4(0.04576909053, -0.02921118672, 0.03088481811, -0.02868522369)),
    CarolVoice(77, vec4(-0.06676157859, -0.06385826521, -0.05551240049, 0.03813227027)), CarolVoice(79, vec4(0.1581917138, -0.03314340417, 0.06059802143, 0.05166070916))
);

int carolFrame(int ticks, int rate) {
    int seconds = ticks / 10000;
    int fraction = ticks % 10000;
    return seconds * rate + fraction * (rate / 10000) + (fraction * (rate % 10000) + 5000) / 10000;
}

uint carolRandom(uint seed, uint index) {
    uint bits = seed + (index + 1u) * 0x9e3779b1u;
    bits = (bits ^ (bits >> 16u)) * 0x7feb352du;
    bits = (bits ^ (bits >> 15u)) * 0x846ca68bu;
    return bits ^ (bits >> 16u);
}

float carolResonance(float cycles, float envelope) {
    return sin(CAROL_TAU * fract(cycles)) * exp(-envelope);
}

float carolMode(float frequency, float ratio, float level, float decay, float age, float envelope, float nyquist) {
    frequency *= ratio;
    envelope /= decay;
    if (frequency >= nyquist || envelope >= 7.0) return 0.0;
    float rolloff = frequency / 9000.0;
    rolloff *= rolloff;
    rolloff *= rolloff;
    return carolResonance(frequency * age, envelope) * level * inversesqrt(1.0 + rolloff * rolloff);
}

vec2 carolTine(CarolNote note, int frame, int rate, int fadeFrames, int pluckFrames) {
    int onset = carolFrame(note.onset, rate);
    int ageFrames = frame - onset;
    if (ageFrames < 0) return vec2(0.0);

    CarolVoice voice = CAROL_VOICES[note.voice];
    float pitch = float(voice.pitch);
    float sampleRate = float(rate);
    float decay = clamp(1.05 * exp2((60.0 - pitch) / 48.0), 0.75, 1.45);
    int stop = onset + int(ceil(decay * 7.0 * sampleRate));
    if (note.damp >= 0) stop = min(stop, carolFrame(note.damp, rate) + fadeFrames);
    if (frame >= stop) return vec2(0.0);

    float age = float(ageFrames) / sampleRate;
    float frequency = 440.0 * exp2((pitch - 69.0) / 12.0);
    float envelope = age / decay;
    float phase = CAROL_TAU * fract(frequency * age);
    float body = sin(phase);
    float bodyDecay = exp(-envelope);
    float velocity = float(note.velocity) / 127.0;
    float value = body * bodyDecay;
    if (envelope < 6.3) value += 0.35 * carolResonance(1.0009 * frequency * age, envelope / 0.9);
    if (envelope < 7.0 * 0.16) {
        float nyquist = sampleRate * 0.45;
        value += (0.42 + 0.88 * velocity) * (
            carolMode(frequency, 6.267, 0.36, 0.16, age, envelope, nyquist) +
            carolMode(frequency, 17.55, 0.09, 0.06, age, envelope, nyquist) +
            carolMode(frequency, 34.39, 0.03, 0.03, age, envelope, nyquist)
        );
    }

    float attack = 1.0;
    if (ageFrames < 9 * pluckFrames) {
        attack -= exp(-float(ageFrames + 1) / (0.0015 * sampleRate));
        if (ageFrames < pluckFrames) {
            uint seed = carolRandom(CAROL_PLUCK_STREAM, uint(voice.pitch) << 16u);
            float noise = float(carolRandom(seed, uint(ageFrames))) * (1.0 / 2147483648.0) - 1.0;
            float fade = float(pluckFrames - ageFrames) / float(pluckFrames);
            value += 0.5 * noise * fade * fade;
        }
    }
    float release = min(1.0, float(stop - frame) / float(fadeFrames));
    vec2 reflection = (body * voice.reflection.xy + cos(phase) * voice.reflection.zw)
        * (bodyDecay * smoothstep(0.012, 0.160, age));
    float pan = clamp((pitch - 60.0) / 90.0, -0.25, 0.25);
    vec2 balance = sqrt(0.5 + vec2(-0.5, 0.5) * pan);
    return (vec2(value) + reflection) * (0.085 * pow(velocity, 1.35) * attack * release) * balance;
}

vec2 mainSound(int samp, float time) {
    if (samp < 0 || !(iSampleRate >= 8000.0 && iSampleRate <= 768000.0)) return vec2(0.0);
    int rate = int(iSampleRate + 0.5);
    int frame = samp % (CAROL_PERIOD * rate);
    int fadeFrames = (rate * 3 + 50) / 100;
    int pluckFrames = (rate * 3 + 500) / 1000;
    uvec3 window = CAROL_BUCKETS[(frame * 2) / rate];
    vec2 wave = vec2(0.0);
    for (int word = 0; word < 2; ++word) {
        uint mask = window[1 + word];
        while (mask != 0u) {
            uint bit = mask & (0u - mask);
            int offset = int(floatBitsToUint(float(bit)) >> 23u) - 127;
            wave += carolTine(CAROL[int(window.x) + 32 * word + offset], frame, rate, fadeFrames, pluckFrames);
            mask ^= bit;
        }
    }
    float tail = 1.0 - smoothstep(float(CAROL_PERIOD) - 1.1, float(CAROL_PERIOD), float(frame) / float(rate));
    return wave * (CAROL_LEVEL * tail);
}
