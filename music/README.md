# Music source

[`we-wish-you-a-merry-christmas.mid`](we-wish-you-a-merry-christmas.mid) is the editable MIDI for the VOXPOOL Music Box arrangement of the traditional English carol. The melody reference is Arthur Warrell’s 1935 edition. The included arrangement is distributed under the [project license](../LICENSE). [University of Bristol Special Collections](https://www.bristol.ac.uk/news/2017/december/we-wish-merry-christmas.html)

Edit the MIDI in a sequencer and export a Standard MIDI File in format 0 or 1 with ticks-per-quarter-note timing. Note onsets must fit within the 60-second loop. The synthesizer uses the score’s onsets and velocities, and a repeated strike on the same tine damps the preceding strike. The inline `CAROL_VOICES` table in [`sound.glsl`](../sound.glsl) contains the room coefficients for each supported pitch.

Run `node tools/pack-sound.mjs` from the repository root to rebuild the event and lookup tables. Run `node tools/pack-sound.mjs --check` to verify the checked-in tables.
