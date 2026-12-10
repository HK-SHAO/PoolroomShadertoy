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

  if (offset !== bytes.length) throw Error("Unexpected data after MIDI tracks");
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
const score = new URL("../music/gymnopedie-no1.mid", import.meta.url);
const [raw, midi] = await Promise.all([readFile(shader, "utf8"), readFile(score)]);
const source = raw.replaceAll("\r\n", "\n");

function soundConstant(name) {
  const expression = new RegExp(`const (?:float|int|uint) ${name} = ([0-9.]+)u?;`);
  const value = Number(source.match(expression)?.[1]);
  if (!Number.isFinite(value) || value <= 0) throw Error(`Invalid Sound constant ${name}`);
  return value;
}

const period = soundConstant("SOUND_PERIOD");
const timescale = soundConstant("SOUND_TICKS_PER_SECOND");
const release = soundConstant("SOUND_RELEASE_TICKS");
const decays = soundConstant("SOUND_DECAYS");
const tickField = 2 ** soundConstant("SOUND_TICK_BITS");
const periodTicks = period * timescale;
const begin = source.indexOf("const uvec2 SOUND_NOTES[");
const end = source.indexOf("int soundFrame(", begin);
if (begin < 0 || end <= begin || periodTicks >= tickField) throw Error("Invalid Sound table layout");

const strikes = midiStrikes(midi);
if (!strikes.length) throw Error("The MIDI score is empty");
const notes = strikes.map(({ time, pitch, velocity }) => {
  const onset = Math.round(time * timescale);
  if (onset >= periodTicks) throw Error("A MIDI note starts outside the Sound loop");
  const decay = Math.min(1.45, Math.max(0.75, 1.05 * 2 ** ((60 - pitch) / 48)));
  return { onset, pitch, velocity, length: Math.ceil(decay * decays * timescale) };
});

for (const sequence of Map.groupBy(notes, (note) => note.pitch).values()) {
  for (const [index, note] of sequence.entries()) {
    const next = sequence[index + 1]?.onset ?? sequence[0].onset + periodTicks;
    note.length = Math.min(note.length, next - note.onset + release);
  }
}

const hex = (word) => `0x${(word >>> 0).toString(16)}u`;
const entries = notes.map(
  ({ onset, pitch, length, velocity }) =>
    `uvec2(${hex(onset + pitch * tickField)}, ${hex(length + velocity * tickField)})`,
);
const adjacentCycles = [...notes, ...notes].map(({ onset, length }, absoluteIndex) => {
  const index = absoluteIndex - notes.length;
  const start = index < 0 ? onset - periodTicks : onset;
  return { index, start, end: start + length };
});
const margin = timescale / 1000;
const buckets = Array.from({ length: period }, (_, second) => {
  const from = second * timescale - margin;
  const to = (second + 1) * timescale + margin;
  const active = adjacentCycles.flatMap(({ index, start, end }) => start <= to && end >= from ? [index] : []);
  const base = active[0] ?? 0;
  let mask = 0;
  for (const index of active) {
    const bit = index - base;
    if (bit >= 32) throw Error(`Sound bucket ${second} spans more than 32 notes`);
    mask |= 1 << bit;
  }
  return `uvec2(${(base + notes.length) % notes.length}u, ${hex(mask)})`;
});

const packed = `${source.slice(0, begin)}${table("uvec2", "SOUND_NOTES", entries, 4)}\n\n${table("uvec2", "SOUND_BUCKETS", buckets, 4)}\n\n${source.slice(end)}`;
if (args[0] === "--check") {
  if (source !== packed) throw Error("Sound tables are stale. Run node tools/pack-sound.mjs.");
} else if (source !== packed) {
  await writeFile(shader, packed);
}
