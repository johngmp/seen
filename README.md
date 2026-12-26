# SEEN

A first-person psychological horror game about Nora Vale, a claims analyst who works late one rainy Friday and realizes someone has been watching her. Made with Godot 4.7.

The full story and design are in [DESIGN.md](DESIGN.md). Asset sources and licenses are in [assets/CREDITS.md](assets/CREDITS.md).

> **Content note:** the game deals with stalking, surveillance and the threat of violence. Support lines are listed in the game's main menu under **Support**.

## Version 1.2

Complete: a prologue, four chapters and an epilogue with three endings, about an hour long.

| Part | Where |
| --- | --- |
| Prologue and Chapter 1 · Overtime | the office, after hours |
| Chapter 2 · The Walk | the street home in the rain |
| Chapter 3 · Last Train | the subway and the closed Marlowe Park station |
| Chapter 4 · Home | her apartment, and the hunt when the lights go out |
| Epilogue | three endings, depending on how she gets out |

There is no voice acting: every line is an animated subtitle, styled by who is speaking. Chapters
you have reached can be replayed from **Chapters** in the main menu.

## Controls

| Action | Key |
| --- | --- |
| Move | W A S D or arrow keys |
| Sprint | Shift |
| Walk slowly (quieter) | Ctrl |
| Crouch | C |
| Interact (press or hold) | E |
| Send a reply (phone up) | E |
| Screenshot a message (phone up) | Left mouse |
| Phone up / down | Tab |
| Phone camera / take photo | Right mouse / left mouse |
| Flip phone camera | R |
| Next message thread | X |
| Flashlight | F |
| Look behind you | Q |
| Hold breath | Space (while hiding) |
| Struggle free | Alternate A and D |
| Pause (and the controls list) | Esc |

A controller works too: Settings and the in-game Controls page list both.

**Graphics.** On first launch the game picks a quality preset and render resolution to suit your
graphics chip (an Apple M-series Mac starts on Medium with MetalFX upscaling). While you play,
adaptive resolution renders fewer pixels if the frame rate drops and climbs back when it recovers.
Both can be changed under Settings → Graphics. High adds baked bounce light in the office and the flat.

## Running it

- **From the editor:** open `project.godot` in Godot 4.7 and press F5.
- **Mac build:** `godot --headless --path . --export-release "macOS" build/macos/SEEN.zip`. The app isn't signed, so the first time, right-click SEEN.app and choose Open (or, if macOS still refuses, System Settings → Privacy & Security → Open Anyway).
- **Windows build:** `godot --headless --path . --export-release "Windows Desktop" build/windows/SEEN.exe`. The game data is built into the exe, so it is a single file.

## Project layout

- `scripts/autoload/`: game state and saves, audio (see [docs/AUDIO.md](docs/AUDIO.md)), HUD and subtitles, playtest log
- `scripts/player/`: the player and the phone
- `scripts/ai/`: the stalker, the director (the menace gauge), sighting points and passers-by (`npc.gd`)
- `scripts/levels/`: level builder helpers and the levels themselves. Geometry is built in code (`*_build.gd`); story beats are in `office.gd`, `street.gd`, `subway.gd` and `home.gd`.
- `scripts/world/`: interactables, doors, light zones, evidence spots, reflective shop windows (`mirror.gd`), traffic (`vehicle.gd`)
- `shaders/`: post-processing, rain on glass, CCTV, city windows, ceiling tiles
- `tools/`: asset download and import scripts, plus headless checks (`tools/check/`). These are not part of the exported game.

## Playtest logs

Each play session writes a plain-text log: the machine, a table per chapter (time played,
times caught, restarts, average and worst frame rate, hitches) and a timed list of events
(checkpoints, catches, evidence, the ending). Settings → Help and playtesting has the folder
button and an off switch. On a Mac the files are in
`~/Library/Application Support/Godot/app_userdata/SEEN/playtest/`.
