# SEEN

A first-person psychological horror game about Nora Vale, a claims analyst who works late one rainy Friday and realises someone has been watching her. Made with Godot 4.7.

The full story and design are in [DESIGN.md](DESIGN.md). Asset sources and licences are in [assets/CREDITS.md](assets/CREDITS.md).

> **Content note:** the game deals with stalking, surveillance and the threat of violence. Support lines are listed in the game's main menu under **Support**.

## Status

| Part | State |
| --- | --- |
| Prologue | Playable |
| Chapter 1 · Overtime (the office) | Playable |
| Chapter 2 · The Walk (street) | Playable |
| Chapter 3 · Last train (subway) | Not started |
| Chapter 4 · Home | Not started |
| Epilogue | Not started |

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
| Pause | Esc |

## Running it

- **From the editor:** open `project.godot` in Godot 4.7 and press F5.
- **Windows build:** `godot --headless --path . --export-release "Windows Desktop" build/windows/SEEN.exe`. Keep `SEEN.exe` and `SEEN.pck` in the same folder.

## Project layout

- `scripts/autoload/`: game state and saves, audio, HUD
- `scripts/player/`: the player and the phone
- `scripts/ai/`: the stalker, the director (the menace gauge), sighting points and passers-by (`npc.gd`)
- `scripts/levels/`: level builder helpers and the levels themselves. Geometry is built in code (`office_build.gd`, `street_build.gd`); story beats are in `office.gd` and `street.gd`.
- `scripts/world/`: interactables, doors, light zones, evidence spots, reflective shop windows (`mirror.gd`), traffic (`vehicle.gd`)
- `shaders/`: post-processing, rain on glass, CCTV, city windows, ceiling tiles
- `tools/`: asset download and import scripts, plus headless checks (`tools/check/`). These are not part of the exported game.

## Playtest logs

Each play session writes a plain-text log: the machine, a table per chapter (time played,
times caught, restarts, average and worst frame rate, hitches) and a timed list of events
(checkpoints, catches, evidence, the ending). Settings → Help and playtesting has the folder
button and an off switch. On a Mac the files are in
`~/Library/Application Support/Godot/app_userdata/SEEN/playtest/`.
