# Sound checks

Run from the project root (needs `ffmpeg` and `numpy`):

1. `python3 tools/check/sound/sound_scan.py` - every sound name the code asks for, checked against
   the files in `assets/audio`; names with no file, and files nothing uses.
2. `python3 tools/check/sound/sound_files.py` - measures every file (peak, loudness, silence before
   the sound, loop seams) into `$TMPDIR/sound_files.json`.
3. Run the automated playthroughs with `SEEN_AUDIO_LOG=1` set: the game then prints an `ALOG` line
   for every sound it plays, with where her ear was. `python3 tools/check/sound/alog.py <log folder>`
   lists sounds played out of earshot, sounds too quiet to hear at her ear, and loops still playing
   into the next scene.
