// SPDX-License-Identifier: GPL-3.0-only
import { readFile, writeFile } from "node:fs/promises";

function midiStrikes(bytes) {
  if (bytes.length < 14 || bytes.toString("ascii", 0, 4) !== "MThd")
    throw Error("Invalid MIDI header");
  const headerLength = bytes.readUInt32BE(4);
  const format = bytes.readUInt16BE(8);
  const tracks = bytes.readUInt16BE(10);
  const division = bytes.readUInt16BE(12);
  if (
    headerLength < 6 ||
    headerLength > bytes.length - 8 ||
    format > 1 ||
    tracks < 1 ||
    (format === 0 && tracks !== 1) ||
    division === 0 ||
    division >= 0x8000
  ) {
    throw Error("Expected a MIDI format 0 or 1 file with ticks-per-quarter-note timing");
  }

  const tempoChanges = [{ tick: 0, micros: 500000 }];
  const strikes = [];
  let offset = 8 + headerLength;
  for (let track = 0; track < tracks; track++) {
    if (offset + 8 > bytes.length || bytes.toString("ascii", offset, offset + 4) !== "MTrk") {
      throw Error(`Invalid MIDI track ${track + 1}`);
    }
    const end = offset + 8 + bytes.readUInt32BE(offset + 4);
    if (end > bytes.length) throw Error("Truncated MIDI track");
    offset += 8;
    let tick = 0;
    let running = 0;
    const byte = () => {
      if (offset >= end) throw Error("Truncated MIDI event");
      return bytes[offset++];
    };
    const dataByte = () => {
      const value = byte();
      if (value >= 128) throw Error("Invalid MIDI data byte");
      return value;
    };
    const variableLength = () => {
      let value = 0;
      for (let i = 0; i < 4; i++) {
        const part = byte();
        value = 128 * value + (part & 127);
        if (part < 128) return value;
      }
      throw Error("Invalid MIDI variable-length value");
    };

    for (;;) {
      tick += variableLength();
      const first = byte();
      const status = first >= 128 ? first : running;
      if (first < 128) offset--;
      running = status < 240 ? status : 0;
      if (status === 255 || status === 240 || status === 247) {
        const type = status === 255 ? byte() : null;
        const size = variableLength();
        if (offset + size > end) throw Error("Truncated MIDI metadata");
        if (type === 0x2f) {
          if (size || offset !== end) throw Error("Invalid MIDI end-of-track event");
          break;
        }
        if (type === 0x51) {
          if (size !== 3) throw Error("Invalid MIDI tempo event");
          const micros = bytes.readUIntBE(offset, 3);
          if (!micros) throw Error("Invalid MIDI tempo");
          tempoChanges.push({ tick, micros });
        }
        offset += size;
        continue;
      }

      if (status < 128 || status >= 240) throw Error("Invalid MIDI channel event");
      const command = status >> 4;
      const pitch = dataByte();
      if (command === 12 || command === 13) continue;
      const velocity = dataByte();
      if (command === 9 && velocity) strikes.push({ tick, pitch, velocity });
    }
  }

  tempoChanges.sort((a, b) => a.tick - b.tick);
  strikes.sort((a, b) => a.tick - b.tick);
  let segment = 0;
  let elapsed = 0;
  return strikes.map(({ tick, pitch, velocity }) => {
    while (tempoChanges[segment + 1]?.tick <= tick) {
      const start = tempoChanges[segment++];
      elapsed += (tempoChanges[segment].tick - start.tick) * start.micros;
    }
    const tempo = tempoChanges[segment];
    const time = (elapsed + (tick - tempo.tick) * tempo.micros) / (division * 1_000_000);
    return { time, pitch, velocity };
  });
}

function table(type, name, entries, width) {
  const lines = [];
  for (let i = 0; i < entries.length; i += width)
    lines.push(`    ${entries.slice(i, i + width).join(", ")}`);
  return `const ${type} ${name}[${entries.length}] = ${type}[](\n${lines.join(",\n")}\n);`;
}

const args = process.argv.slice(2);
if (args.length && (args.length !== 1 || args[0] !== "--check")) {
  throw Error("Usage: node tools/pack-sound.mjs [--check]");
}

const shader = new URL("../sound.glsl", import.meta.url);
const score = new URL("../music/we-wish-you-a-merry-christmas.mid", import.meta.url);
const [raw, midi] = await Promise.all([readFile(shader, "utf8"), readFile(score)]);
const source = raw.replaceAll("\r\n", "\n");
const period = Number(source.match(/const int CAROL_PERIOD = (\d+);/)?.[1]);
const begin = source.indexOf("const CarolNote CAROL[");
const end = source.indexOf("const CarolVoice CAROL_VOICES[");
if (!period || begin < 0 || end <= begin) throw Error("Missing Sound table markers");

const timescale = 10000;
const release = 0.03;
const pitches = Array.from(source.slice(end).matchAll(/CarolVoice\((\d+), vec4\(/g), ([, pitch]) =>
  Number(pitch),
);
const strikes = midiStrikes(midi);
if (!strikes.length) throw Error("The MIDI score is empty");
const previousByPitch = new Map();
const notes = strikes.map(({ time, pitch, velocity }) => {
  const voice = pitches.indexOf(pitch);
  if (voice < 0) throw Error(`MIDI pitch ${pitch} needs a voice entry in sound.glsl`);
  if (Math.round(time * timescale) >= period * timescale)
    throw Error("The MIDI score exceeds the Sound loop");
  const lifetime = 7 * Math.min(1.45, Math.max(0.75, 1.05 * 2 ** ((60 - pitch) / 48)));
  const previous = previousByPitch.get(pitch);
  if (previous && time + release < previous.time + previous.lifetime) previous.damp = time;
  const note = { time, velocity, voice, lifetime, damp: Infinity };
  previousByPitch.set(pitch, note);
  return note;
});

const entries = notes.map(
  ({ time, damp, voice, velocity }) =>
    `CarolNote(${Math.round(time * timescale)}, ${Number.isFinite(damp) ? Math.round(damp * timescale) : -1}, ${voice}, ${velocity})`,
);
const buckets = Array.from({ length: period * 2 }, (_, bucket) => {
  const from = bucket / 2 - 0.001;
  const to = (bucket + 1) / 2 + 0.001;
  const active = notes.flatMap(({ time, lifetime, damp }, index) =>
    time <= to && Math.min(damp + release, time + lifetime) >= from ? [index] : [],
  );
  const start = active[0] ?? 0;
  const words = [0, 0];
  for (const index of active) {
    const bit = index - start;
    if (bit >= 64) throw Error(`Sound bucket ${bucket} spans more than 64 notes`);
    words[bit >> 5] |= 1 << (bit & 31);
  }
  return `uvec3(${start}u, ${words.map((word) => `0x${(word >>> 0).toString(16)}u`).join(", ")})`;
});

const packed = `${source.slice(0, begin)}${table("CarolNote", "CAROL", entries, 4)}\n\n${table("uvec3", "CAROL_BUCKETS", buckets, 3)}\n\n${source.slice(end)}`;
if (args[0] === "--check") {
  if (source !== packed) throw Error("Sound tables are stale. Run node tools/pack-sound.mjs.");
} else if (source !== packed) {
  await writeFile(shader, packed);
}
