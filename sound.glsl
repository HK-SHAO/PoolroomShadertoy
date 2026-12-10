// SPDX-FileCopyrightText: 2026 HK-SHAO
// SPDX-License-Identifier: GPL-3.0-only

precision highp float;
precision highp int;

const int SOUND_PERIOD = 90;
const int SOUND_TICKS_PER_SECOND = 5000;
const int SOUND_RELEASE_TICKS = 150;
const float SOUND_DECAYS = 5.5;
const uint SOUND_TICK_BITS = 19u;
const uint SOUND_TICK_MASK = (1u << SOUND_TICK_BITS) - 1u;
const float SOUND_TAU = 6.283185307179586;

// Erik Satie, Gymnopédie No. 1. VOXPOOL arrangement after Mutopia Project no. 37.
const uvec2 SOUND_NOTES[227] = uvec2[](
    uvec2(0x1580005u, 0x1a058eau), uvec2(0x2100eebu, 0x1282cb3u), uvec2(0x1d80eecu, 0x1285943u), uvec2(0x1f00efau, 0x1285950u),
    uvec2(0x1302be7u, 0x1a859dau), uvec2(0x1c83af2u, 0x13059f7u), uvec2(0x2103b08u, 0x1302d2fu), uvec2(0x1e83b09u, 0x1305a02u),
    uvec2(0x1585859u, 0x1b05a21u), uvec2(0x1d86799u, 0x13059ecu), uvec2(0x21067a1u, 0x1302d54u), uvec2(0x1f067b4u, 0x13059dfu),
    uvec2(0x130852bu, 0x1b85984u), uvec2(0x1c89453u, 0x1385930u), uvec2(0x210945fu, 0x1382d19u), uvec2(0x1e89475u, 0x138591fu),
    uvec2(0x158b1e4u, 0x1c0587fu), uvec2(0x210c0e2u, 0x1402ca9u), uvec2(0x1d8c0efu, 0x1405837u), uvec2(0x270c0fau, 0x2482ca0u),
    uvec2(0x1f0c0fdu, 0x1405840u), uvec2(0x288cf8fu, 0x258534au), uvec2(0x130de19u, 0x1c857c3u), uvec2(0x278de39u, 0x26855bbu),
    uvec2(0x1c8ecedu, 0x14057a9u), uvec2(0x210ecf5u, 0x1402c3eu), uvec2(0x1e8ecfeu, 0x14057bbu), uvec2(0x270ed04u, 0x27856fau),
    uvec2(0x248fb77u, 0x2881dc4u), uvec2(0x15909cdu, 0x1c8579bu), uvec2(0x23909f9u, 0x298603bu), uvec2(0x1d91890u, 0x14857ceu),
    uvec2(0x211189du, 0x1482c11u), uvec2(0x24918a5u, 0x2a85d7du), uvec2(0x1f118a7u, 0x14857cdu), uvec2(0x25126fbu, 0x2a85c26u),
    uvec2(0x1313546u, 0x1c8580du), uvec2(0x229356au, 0x298630cu), uvec2(0x1c94400u, 0x1485863u), uvec2(0x2114418u, 0x1481d77u),
    uvec2(0x1e94423u, 0x1485856u), uvec2(0x15960d2u, 0x1c858dau), uvec2(0x21160f9u, 0x2580f5eu), uvec2(0x2116fc1u, 0x1482ca3u),
    uvec2(0x1d96fc8u, 0x14858f7u), uvec2(0x1f16fdeu, 0x14858efu), uvec2(0x1318cbdu, 0x1c85955u), uvec2(0x1c99bcdu, 0x14059b2u),
    uvec2(0x2119bceu, 0x1402cf1u), uvec2(0x1e99be3u, 0x14059b4u), uvec2(0x159b916u, 0x1c05a91u), uvec2(0x1d9c829u, 0x1405a4fu),
    uvec2(0x211c829u, 0x1402d6cu), uvec2(0x1f1c837u, 0x1405a5du), uvec2(0x131e57cu, 0x1b859b5u), uvec2(0x1c9f4e9u, 0x13858e2u),
    uvec2(0x211f4ffu, 0x1382d81u), uvec2(0x1e9f501u, 0x13858ecu), uvec2(0x15a1311u, 0x1b05733u), uvec2(0x1da21e2u, 0x13056f6u),
    uvec2(0x21221eau, 0x1302bebu), uvec2(0x1f221feu, 0x13056e6u), uvec2(0x2722200u, 0x2382bf1u), uvec2(0x28a3059u, 0x240534au),
    uvec2(0x1323e9bu, 0x1a85681u), uvec2(0x27a3ecbu, 0x24055bbu), uvec2(0x1ca4d35u, 0x1305688u), uvec2(0x2124d3fu, 0x1302b8du),
    uvec2(0x1ea4d57u, 0x1305677u), uvec2(0x2724d5bu, 0x24856fau), uvec2(0x24a5b8eu, 0x2581d5eu), uvec2(0x15a69aeu, 0x1a0902eu),
    uvec2(0x23a69d2u, 0x258603bu), uvec2(0x2127836u, 0x1282b90u), uvec2(0x1da7842u, 0x128726fu), uvec2(0x1f2784eu, 0x1286d95u),
    uvec2(0x24a7856u, 0x260480cu), uvec2(0x2528678u, 0x2705c26u), uvec2(0x1329486u, 0x1a09af9u), uvec2(0x22a94b0u, 0x268630cu),
    uvec2(0x1caa327u, 0x1282be7u), uvec2(0x212a330u, 0x1282bf6u), uvec2(0x1eaa338u, 0x1282befu), uvec2(0x152bfa8u, 0x1a09247u),
    uvec2(0x24abfccu, 0x2585d7du), uvec2(0x1cace78u, 0x12875cau), uvec2(0x212ce90u, 0x1282c89u), uvec2(0x1eace91u, 0x1286f2eu),
    uvec2(0x11aeb6fu, 0x1a89bc3u), uvec2(0x272eb95u, 0x24856fau), uvec2(0x1dafa7cu, 0x1302d1au), uvec2(0x212fa83u, 0x130676fu),
    uvec2(0x1f2fa98u, 0x13059b8u), uvec2(0x14317c2u, 0x1b02d50u), uvec2(0x20317f3u, 0x2386a77u), uvec2(0x1db2700u, 0x1302d43u),
    uvec2(0x1bb270au, 0x130793du), uvec2(0x143447cu, 0x1b89690u), uvec2(0x21b53aau, 0x13865f3u), uvec2(0x1db53adu, 0x138726fu),
    uvec2(0x1f353bau, 0x1382d8fu), uvec2(0x133711bu, 0x1c05a0cu), uvec2(0x1ab8096u, 0x1c07ccbu), uvec2(0x1cb809cu, 0x1402d9du),
    uvec2(0x1f380b3u, 0x1406d95u), uvec2(0x10b9ed2u, 0x1c89bc3u), uvec2(0x22b9f02u, 0x250630cu), uvec2(0x1cbada3u, 0x14075cau),
    uvec2(0x203adaau, 0x1402c41u), uvec2(0x1e3adb4u, 0x14070cbu), uvec2(0x23badc6u, 0x2583a95u), uvec2(0x243bc30u, 0x2684965u),
    uvec2(0x133ca91u, 0x1c82c11u), uvec2(0x263cab7u, 0x2785987u), uvec2(0x203d955u, 0x1482c1fu), uvec2(0x1dbd959u, 0x1482c2du),
    uvec2(0x1bbd969u, 0x1482c27u), uvec2(0x253d96du, 0x2801d66u), uvec2(0x23be7c5u, 0x2882c38u), uvec2(0x133f60cu, 0x1c82c3fu),
    uvec2(0x253f63du, 0x2982c40u), uvec2(0x19404d5u, 0x1c88251u), uvec2(0x20404deu, 0x1486a77u), uvec2(0x1dc04f0u, 0x148726fu),
    uvec2(0x1bc04fau, 0x148793du), uvec2(0x24404ffu, 0x2a05ed9u), uvec2(0x23c1367u, 0x2a8603bu), uvec2(0x13421b5u, 0x1c82cacu),
    uvec2(0x25421e7u, 0x2a84a4bu), uvec2(0x184309du, 0x1c82cc3u), uvec2(0x1a4309du, 0x1c87e9cu), uvec2(0x1cc30aeu, 0x1482cc2u),
    uvec2(0x1f430c7u, 0x1482cc0u), uvec2(0x1344dcbu, 0x1c82d08u), uvec2(0x1845ccau, 0x1c88623u), uvec2(0x1cc5cdau, 0x1402d04u),
    uvec2(0x1f45cf1u, 0x1406d95u), uvec2(0x1b45cf7u, 0x1407b01u), uvec2(0x2546b9cu, 0x2505963u), uvec2(0x1347a3du, 0x1c02d13u),
    uvec2(0x2647a58u, 0x2585953u), uvec2(0x1cc8948u, 0x1402cfau), uvec2(0x20c8958u, 0x14068f0u), uvec2(0x1e4895au, 0x1402d03u),
    uvec2(0x26c896bu, 0x260583eu), uvec2(0x27c9823u, 0x27055bbu), uvec2(0x134a6bau, 0x1b82cbeu), uvec2(0x28ca6e5u, 0x270534au),
    uvec2(0x1ccb5acu, 0x1385806u), uvec2(0x204b5b8u, 0x1382c8cu), uvec2(0x1e4b5c7u, 0x13870cbu), uvec2(0x244b5cdu, 0x2805ed9u),
    uvec2(0x254c469u, 0x2881e01u), uvec2(0x134d2e2u, 0x1b02c2eu), uvec2(0x264d315u, 0x2805987u), uvec2(0x194e1a5u, 0x1b08251u),
    uvec2(0x204e1aeu, 0x1306a77u), uvec2(0x1dce1c0u, 0x130726fu), uvec2(0x1bce1cau, 0x130793du), uvec2(0x254e1d4u, 0x2681d6fu),
    uvec2(0x23cf032u, 0x250603bu), uvec2(0x134fe7au, 0x1a82ba8u), uvec2(0x254feadu, 0x2304934u), uvec2(0x1850d0au, 0x1a82c0eu),
    uvec2(0x1a50d0au, 0x1a87e9cu), uvec2(0x1cd0d1cu, 0x1302c0bu), uvec2(0x1f50d33u, 0x1302c0cu), uvec2(0x135298cu, 0x1a09af9u),
    uvec2(0x1853882u, 0x1a08623u), uvec2(0x1cd3891u, 0x12857b6u), uvec2(0x1f538a9u, 0x1286d95u), uvec2(0x1b538afu, 0x1287b01u),
    uvec2(0x255474bu, 0x2285c26u), uvec2(0x14555dfu, 0x1a08388u), uvec2(0x27d5605u, 0x22855bbu), uvec2(0x2056478u, 0x1286a77u),
    uvec2(0x1dd647bu, 0x12857bdu), uvec2(0x21d648eu, 0x12865f3u), uvec2(0x15580e6u, 0x1a09247u), uvec2(0x275811au, 0x27056fau),
    uvec2(0x1cd8fb1u, 0x12875cau), uvec2(0x2158fc6u, 0x1282c68u), uvec2(0x1ed8fd5u, 0x12858c7u), uvec2(0x11dac91u, 0x1a89bc3u),
    uvec2(0x23dacb4u, 0x2781e2eu), uvec2(0x215bb98u, 0x1305987u), uvec2(0x1ddbba2u, 0x130726fu), uvec2(0x22dbbaau, 0x2782cfbu),
    uvec2(0x1f5bbb5u, 0x1306d95u), uvec2(0x23dca4cu, 0x278603bu), uvec2(0x145d8d1u, 0x1b02d30u), uvec2(0x24dd8feu, 0x2802d26u),
    uvec2(0x205e7e6u, 0x1306a77u), uvec2(0x1ede806u, 0x1302d1eu), uvec2(0x22de80fu, 0x1302d28u), uvec2(0x255e811u, 0x2802d1cu),
    uvec2(0x265f6c0u, 0x2802d1au), uvec2(0x146056bu, 0x1b82d13u), uvec2(0x24e058eu, 0x2885d7du), uvec2(0x1ce147cu, 0x1382ceeu),
    uvec2(0x2161489u, 0x1381e20u), uvec2(0x1ee148eu, 0x1386f2eu), uvec2(0x2561497u, 0x2885c26u), uvec2(0x22e14a1u, 0x1384a1cu),
    uvec2(0x2662344u, 0x2805987u), uvec2(0x14631e8u, 0x1c09690u), uvec2(0x2163213u, 0x278585cu), uvec2(0x17e40d1u, 0x1c08816u),
    uvec2(0x1ce40d4u, 0x14075cau), uvec2(0x1f640f9u, 0x1400f27u), uvec2(0x1a64f65u, 0x1c07e9cu), uvec2(0x1de4f6fu, 0x140726fu),
    uvec2(0x21e4f80u, 0x14065f3u), uvec2(0x1f64f8au, 0x1403aedu), uvec2(0x16e5e01u, 0x1c82c4fu), uvec2(0x2465e24u, 0x2505ed9u),
    uvec2(0x1be5e25u, 0x140793du), uvec2(0x22e5e27u, 0x2502c45u), uvec2(0x1e65e29u, 0x25070cbu), uvec2(0x2065e30u, 0x2506a77u),
    uvec2(0x13689aeu, 0x1c8809fu), uvec2(0x19689b4u, 0x1c88251u), uvec2(0x16e89bau, 0x1c88c13u), uvec2(0x22e89d6u, 0x258630cu),
    uvec2(0x21689d9u, 0x2586378u), uvec2(0x25689e1u, 0x2585c26u), uvec2(0x1f689e1u, 0x258637fu)
);

const uvec2 SOUND_BUCKETS[90] = uvec2[](
    uvec2(220u, 0x7ffu), uvec2(220u, 0x787u), uvec2(220u, 0xf87u), uvec2(0u, 0xffu),
    uvec2(0u, 0x1fdu), uvec2(2u, 0x3ffu), uvec2(4u, 0x1fbu), uvec2(5u, 0x7fdu),
    uvec2(8u, 0xfbu), uvec2(8u, 0x1ffbu), uvec2(12u, 0x3fbu), uvec2(12u, 0xffbu),
    uvec2(13u, 0xfffdu), uvec2(16u, 0x7ff5u), uvec2(18u, 0x1fffdu), uvec2(22u, 0xffb7u),
    uvec2(24u, 0x1ffedu), uvec2(29u, 0xff7u), uvec2(29u, 0x1fff7u), uvec2(33u, 0x1dbdu),
    uvec2(36u, 0x7b7u), uvec2(38u, 0xfedu), uvec2(41u, 0x3f9u), uvec2(44u, 0x3ffu),
    uvec2(46u, 0x1fbu), uvec2(47u, 0x7fdu), uvec2(50u, 0xfbu), uvec2(50u, 0x1ffbu),
    uvec2(54u, 0x3fbu), uvec2(54u, 0xffbu), uvec2(55u, 0xfffdu), uvec2(58u, 0x7febu),
    uvec2(59u, 0x3fff5u), uvec2(64u, 0xffb7u), uvec2(66u, 0x1ffedu), uvec2(71u, 0xffbu),
    uvec2(71u, 0x1fffbu), uvec2(71u, 0x1f1d9u), uvec2(71u, 0x7f189u), uvec2(71u, 0x3ff081u),
    uvec2(78u, 0x1fee1u), uvec2(78u, 0x7fea1u), uvec2(83u, 0x7f75u), uvec2(83u, 0x3fb21u),
    uvec2(88u, 0x1f49u), uvec2(88u, 0x1ff41u), uvec2(88u, 0x1ef01u), uvec2(96u, 0x7efu),
    uvec2(97u, 0x7ff7u), uvec2(97u, 0x1ffb5u), uvec2(97u, 0x1fffa1u), uvec2(102u, 0x7ffbdu),
    uvec2(102u, 0xff7ab9u), uvec2(105u, 0x3fe115u), uvec2(105u, 0xfffc105u), uvec2(105u, 0xfff0001u),
    uvec2(121u, 0x1fffu), uvec2(121u, 0x3ffbfu), uvec2(121u, 0xff22fu), uvec2(121u, 0xffe201u),
    uvec2(130u, 0x3ffd1u), uvec2(130u, 0x3ffdd1u), uvec2(134u, 0x7fd5du), uvec2(134u, 0x3fffd49u),
    uvec2(134u, 0x7ffe901u), uvec2(147u, 0xffdbu), uvec2(148u, 0x7f7cdu), uvec2(150u, 0x3fdf1u),
    uvec2(155u, 0x1ffafu), uvec2(155u, 0xff2afu), uvec2(155u, 0x7ff209u), uvec2(164u, 0x3ff9u),
    uvec2(164u, 0x7fff9u), uvec2(167u, 0xfffbu), uvec2(167u, 0x3ffdbu), uvec2(167u, 0x7fff43u),
    uvec2(173u, 0x7f6e5u), uvec2(178u, 0x3ffb5u), uvec2(178u, 0x1ffda5u), uvec2(178u, 0x3ffcda1u),
    uvec2(183u, 0x3fe269u), uvec2(183u, 0x7ffc209u), uvec2(183u, 0x7ffc8201u), uvec2(198u, 0x3ff7f9u),
    uvec2(201u, 0x7fefbu), uvec2(201u, 0x3fffef9u), uvec2(205u, 0x3fecedu), uvec2(205u, 0x3fecedu),
    uvec2(205u, 0x3fec65u), uvec2(210u, 0x1fd41u)
);

int soundFrame(int ticks, int rate) {
    int seconds = ticks / SOUND_TICKS_PER_SECOND;
    uint fraction = uint(ticks % SOUND_TICKS_PER_SECOND);
    uint scale = uint(SOUND_TICKS_PER_SECOND);
    return seconds * rate + int((fraction * uint(rate) + scale / 2u) / scale);
}

float soundResonance(float cycles, float decay) {
    return sin(SOUND_TAU * fract(cycles)) * exp(-decay);
}

vec2 soundTine(uvec2 note, int frame, int period, int rate, int releaseFrames) {
    int frames = frame - soundFrame(int(note.x & SOUND_TICK_MASK), rate);
    if (frames < 0) frames += period;
    int remaining = soundFrame(int(note.y & SOUND_TICK_MASK), rate) - frames;
    if (remaining <= 0) return vec2(0.0);

    float pitch = float(note.x >> SOUND_TICK_BITS);
    float velocity = float(note.y >> SOUND_TICK_BITS) / 127.0;
    float frequency = 440.0 * exp2((pitch - 69.0) / 12.0);
    float nyquist = float(rate) * 0.45;
    if (frequency * 1.0009 >= nyquist) return vec2(0.0);
    float age = float(frames) / float(rate);
    float cycles = age * frequency;
    float decay = age / clamp(1.05 * exp2((60.0 - pitch) / 48.0), 0.75, 1.45);
    float body = soundResonance(cycles, decay);
    float twin = 0.18 * soundResonance(cycles * 1.0009, decay / 0.9);
    if (decay < SOUND_DECAYS * 0.16 && frequency * 6.267 < nyquist) {
        body += (0.05 + 0.11 * velocity) * soundResonance(cycles * 6.267, decay / 0.16);
    }

    float attack = age < 0.05 ? 1.0 - exp(-age / 0.006) : 1.0;
    float release = min(1.0, float(remaining) / float(releaseFrames));
    float pan = clamp((pitch - 60.0) / 90.0, -0.25, 0.25);
    vec2 balance = sqrt(0.5 + vec2(-0.5, 0.5) * pan);
    return (body + vec2(0.7, 1.3) * twin) * balance * (0.0765 * pow(velocity, 1.35) * attack * release);
}

vec2 mainSound(int samp, float time) {
    if (samp < 0 || !(iSampleRate >= 8000.0 && iSampleRate <= 768000.0)) return vec2(0.0);
    int rate = int(iSampleRate + 0.5);
    int period = SOUND_PERIOD * rate;
    int frame = samp % period;
    int releaseFrames = soundFrame(SOUND_RELEASE_TICKS, rate);
    uvec2 window = SOUND_BUCKETS[frame / rate];
    vec2 wave = vec2(0.0);
    for (uint mask = window.y; mask != 0u; mask &= mask - 1u) {
        uint bit = mask & (0u - mask);
        int index = int(window.x) + int(floatBitsToUint(float(bit)) >> 23u) - 127;
        if (index >= SOUND_NOTES.length()) index -= SOUND_NOTES.length();
        wave += soundTine(SOUND_NOTES[index], frame, period, rate, releaseFrames);
    }
    int hostEdge = min(samp, 2 * period - 1 - samp);
    if (hostEdge >= 0 && hostEdge < releaseFrames) {
        wave *= smoothstep(0.0, float(releaseFrames), float(hostEdge));
    }
    return wave;
}
