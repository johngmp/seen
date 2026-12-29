# Sound in SEEN

How the mix works, and where the sounds come from. Code: `scripts/autoload/audio.gd`.

## Buses

| Bus | What goes on it | Effects |
|---|---|---|
| SFX | footsteps, doors, objects, his steps, vehicles | room reverb (follows the space), inner low-pass |
| Ambience | room tone, hums, drips, crowd | low-pass, scare duck (Amplify), inner low-pass |
| Exterior → Ambience | rain, traffic, wind, sirens | low-pass that closes when she is indoors (`set_exterior_cutoff`) |
| Music | drones (`set_intensity`) | inner low-pass |
| Stinger | scare stings | none |
| Phone, Voice | her phone, spoken lines | none |
| Body | her heartbeat, breath, gasps | none: inside her head |
| Master | everything | gentle compressor, hard limiter at -0.5 dB |

## The room follows her

Four times a second, `_update_space` casts 12 rays from the camera (8 level, 4 angled up) and
one straight up, then eases the SFX reverb toward what they found:

- **Outdoors:** nothing overhead, or several rays escape, or the angled rays see sky past a canopy. Short, dry slap-back, a little more between buildings.
- **Indoors:** room size, damping, wet level and pre-delay scale with the mean ray distance. A carpeted room is deader, and a long narrow space (a corridor, the carriage, a covered walkway) is capped at corridor size, with a little more ring.

Ceilings that have no collision (nobody can reach them) get an audio-only collider on layer 10
(`Audio.AUDIO_LAYER`) in `Builder.box`, so the rays know there is a roof. Navigation and every
gameplay ray use layer 1 only, so this layer changes nothing else.

Run with `SEEN_AUDIO_DBG=1` to print each change of space and of occlusion.

## Walls between her and a sound

Every sound placed in the world (`play_at`, `step` with a position, `loop_at`) is tracked. Ten
times a second a ray from her ear to the sound (stopping 35 cm short, so the wall a fitting is
mounted on doesn't count) decides whether it is behind something. Blocked sounds glide down to a
900 Hz low-pass. One-shots also drop 7 dB; loops keep their volume, so scripted fades still work.
His footsteps in the next room sound like the next room.

## Moments

- **Holding her breath:** the world's buses close to 1.4 kHz and her Body bus comes up 4 dB, so she hears her own heartbeat over a muffled room. The world opens again when she lets go or gasps.
- **Stingers:** `stinger()` drops the ambience 9 dB for a quarter second and brings it back over two, so the sting lands in a hole instead of on the rain.
- **Footsteps:** never the same sample twice in a row, with small random pitch and level changes.
- **Cars and the bus:** Doppler on the engine loop, switched on two frames after the car is placed, so the jump to its start point isn't heard as speed.

## Sources

Recorded sounds live in `assets/audio/sfx/` and take precedence over synthesized ones of the same
name in `assets/audio/synth/` (made by `tools/synth_sounds.py`). Credits for every recorded sound
are in `assets/CREDITS.md`.

### What is recorded and what is still synthesized

- **Recorded (60):**
  - every footstep set: carpet, hard floor, wet street, his heavy steps, his running steps, his bare feet, the fire escape
  - her breathing (uneasy, panicked, the gasp) and his breathing, played lower so it reads as a man's
  - room tone and ambience: city traffic, station hall, tunnel wind, office air conditioning, vending machines and fridges, rain on the roof, the shower drip
  - objects: deadbolt, door chain, gate chain, knocking, dropped keys, camera shutter, phone buzz, a falling plank, the shop bell, the fuse box, the lamp dying, typing
- **Still synthesized:** the score (drones, stingers, risers, the chase pulse), phone and UI tones, and machinery no CC0 recording was found for: train, escalator, turnstiles, printer, shutters, sirens, TV, cars and the bus.

Recorded loudness: footsteps get a per-surface gain in `Audio.STEP_GAIN`. Loops were mastered to about -20 LUFS and their call sites adjusted. Long recordings used as short moments (tunnel gusts, a burst of typing, rain on the window) fade out with `Audio.cut()`.

## Sound pass (1.2.7)

Checked with `tools/check/sound/` (see its README): every sound name in the code has a file; no file
peaks over full scale; loops have no gap or jump at the seam (`siren_loop` is a seamless copy of
`siren_far` for the looping sirens; the one-shot keeps its fades); street footsteps (`concrete`)
are lifted to match the others; the duplicate synthesized copies of recorded sounds were removed.
