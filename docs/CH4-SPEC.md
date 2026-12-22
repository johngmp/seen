# Chapter 4 "Home": build contract

This file is the contract between the three parts of Chapter 4, which are written in parallel:

1. `scripts/levels/home_build.gd`: `class_name HomeBuild extends Level`. Geometry, props, lights and named handles. No story logic.
2. `scripts/levels/home.gd`: `extends HomeBuild`. Story beats (DESIGN §7.4), the hunt AI, the three exits, the reveal and the epilogue (§7.5).
3. Tools and glue: `scenes/home.tscn`, `Game.chapter_scene("home")`, the Chapter 3 → 4 hand-off, `tools/check/home_auto.*`, `tools/check/home_gallery.*` and new sounds.

Units are metres. Y is up. The street is on +Z.

## Layout

`const F := 9.0` is the top of the 4th-floor slab. Ceilings are 2.7 m above each floor. Floor-to-floor is 3.0 m (ground y=0, floors at 3, 6, 9, and the roof at 12).

**Building:** x -9..11, z -18..0. The front façade is at z=0 and faces the street (+Z). It is 5 storeys high (y 0..15) with a cornice.

**Street (ground, y=0):**
- Sidewalk: z 0..3, kerb at z 3, top at y 0.12.
- Road: z 3..10.
- Far sidewalk: z 10..13.
- Opposite buildings: façades at z 13, with some lit windows.
- Street lamps: at (-4, 0, 2.6) and (7, 0, 2.6). The second one throws light into 4B's windows.
- Rain: a GPUParticles3D `rain` that follows the player while outdoors.

**Ground floor:**
- Entrance: glass door at x -2.5 on z=0, 1.0 wide.
- Lobby: x -5..2, z -10..0.
- Mailboxes: on the west wall x=-5, z -7..-3, a bank of 4x4 small doors labelled 1A..4D. 4B's door is at (-4.95, 1.3, -5.0).
- Elevator: door on the north wall z=-10, centred at x -1. It has an "OUT OF ORDER" paper sign.
- Lighting: a buzzing ceiling light, and a noticeboard.

**Stairwell (all floors):** x -9..-5, z -14..-8.
- Floor landing on every floor: x -9..-5, z -10.5..-8, at y = 3k.
- Flight A (up, going north): x -9..-7, z -10.5 → -13, rising 1.5 m in 9 steps.
- Mid landing: x -9..-5, z -14..-13 at y 3k+1.5.
- Flight B (up, going south): x -7..-5, z -13 → -10.5, rising to the next floor landing.
- Rails.
- Walls: x=-9, z=-14, z=-8, and x=-5 with an opening at z -10..-8.5 on each floor.
- Doors in that opening: the ground floor opens to the lobby with no door. Floors 1 and 2 have closed, locked fire doors labelled "1" and "2", with message "Not my floor." Floor 3 (the 4th storey, y=9) has its fire door propped open, with a "4" sign.
- Collision: use sloped invisible blockers for the flights, as office_build does for its stairs.

**4th-floor corridor (y=F):** x -5..11, z -10..-8.5.
- Doors: 4A at x -2.0 on the south wall (locked). 4B at x 4.4 on the south wall (Nora's). 4C at x 4.4 on the north wall (Mr. Lindqvist, locked). 4D at x 8.5 on the north wall (locked).
- A small window at the east end x=11.
- Warm light leaks under 4C's door: `light_4c`, an OmniLight3D just inside.
- Behind 4C: a lit vestibule, 1.5 m deep, used by ending A when the door opens.

**Apartment 4B:** x 0..11, z -8.5..0, floor y=F.
- **Inner hall:** x 3.6..5.2, z -8.5..-4.6.
  - Front door: on z=-8.5, centred x 4.4, 0.9 wide.
  - Coat hooks: west wall, near z -7.6.
  - Console with a key bowl: west wall at z -6.3.
  - Fuse box: east wall at (5.18, F+1.55, -7.9).
  - The hall opens into the living room at z=-4.6, across its full width.
- **Bathroom:** x 0..3.6, z -8.5..-4.6.
  - Doorway: on x=3.6 at z -5.4, 0.8 wide.
  - Bathtub: along the north wall, x 0.05..1.75, z -8.45..-7.7, with a shower-curtain rail and a curtain.
  - Sink with mirror: against the north wall at x 2.8.
  - Toilet: against the west wall at z -6.0.
  - Towels, a bathmat, and a window high on the west wall? No: there is no window (it's an inner room).
- **Hall closet:** x 5.2..6.4, z -8.5..-5.6. Its door is on x=5.2, centred z -6.4. Coats inside.
- **Living room and kitchen:** x 0..6.4, z -4.6..0. The 1.2 m wide alcove at x 5.2..6.4, z -5.6..-4.6 belongs to the living room (bookshelf).
  - Kitchen: counters along the west wall (x 0..0.62, z -3.9..-1.0) and along the north wall (z -4.6..-3.98, x 0..2.8). Fridge in the north-west corner (x 0..0.75, z -4.6..-3.9). Cooker (`electric_stove`) in the west run. Sink in the north run. Kettle on the counter at (1.6, F+0.92, -4.3).
  - USB charger: hidden camera 3, plugged into a socket above the counter at (0.03, F+1.15, -2.4), facing +X.
  - Dining: `round_wooden_table_01` (scale 0.8) at (1.9, F, -1.7) with two `dining_chair_02`.
  - Sofa: back toward the dining area, at (3.7, F, -2.3), facing +X (toward the TV).
  - TV: flat TV on a low media unit against the east wall x=6.4, centred z -2.3. Its standby LED is `tv_standby` (light plus emissive).
  - Also: coffee table, the armchair (`mid_century_lounge_chair`) at (5.6, F, -0.8) facing the sofa or TV, rug, floor lamp, plants, shelves, picture frames.
  - Smoke detector: hidden camera 1, on the ceiling at (3.6, F+2.7, -2.0).
  - Front windows: on z=0 at x 1.0..2.4 and x 3.6..5.4, sill 0.9, top 2.3, with curtains.
  - Fridge photo: a magnet photo on the fridge door, 0.15 x 0.1, of Nora and Jess.
- **Bedroom:** x 6.4..11, z -8.5..0.
  - Doorway: on x=6.4 at z -3.8, 0.85 wide.
  - Wardrobe closet: along the north wall, x 6.7..10.2, z -8.5..-7.6, with two hinged doors. The closet is deep enough for a person to have hidden in it.
  - Double bed: headboard against the east wall x=11, centred z -4.4, 1.6 wide and 2.1 long, so x 8.9..11 by z -5.2..-3.6. Raised on legs so she can hide under it.
  - Nightstand: at (10.7, F, -2.95). The alarm clock (hidden camera 2) sits on it, facing -X (watching the room).
  - Desk with laptop: against the west wall x=6.4, at z -1.5, facing +X, with a chair.
  - Front: a window on z=0 at x 6.9..8.3, and a balcony sliding door at x 8.9..10.5 (top 2.2).
  - Balcony: x 8.6..11, z 0..1.3 at F, with a railing. It connects to a fire escape (`modular_fire_escape`, or pieces of it) running down the façade to the sidewalk.

## Names HomeBuild exposes (home.gd relies on these)

All Interactables start **disabled**. home.gd enables and wires them.

```
const F := 9.0
const START := Vector3(-2.5, 0.05, 6.0)          # on the street, facing the entrance (yaw 180)
const APT_ENTRY := Vector3(4.4, F + 0.05, -9.2)  # corridor, outside 4B

var rain: GPUParticles3D
var lobby_door: Door                    # the entrance glass door, closed, unlocked
var mailbox_use: Interactable           # "Check the mailbox"
var stair_doors: Array[Door]            # fire doors on floors 1, 2 (locked)
var door_4b: Door                       # Nora's front door (hinge on the west side)
var chain_on: Node3D                    # the door chain hooked on (visible when on)
var chain_off: Node3D                   # the chain hanging loose (visible when off)
var lock_uses: Array[Interactable]      # two deadbolts on the inside of 4B's door, hold 2 s
var door_4c: Door                       # Lindqvist (locked); ending A opens it
var light_4c: OmniLight3D
var fuse_door: Node3D                   # pivot of the fuse box door (rotation.y 0 = shut)
var keys_use: Interactable              # "Put your keys in the bowl"
var coat_use: Interactable              # "Hang up your coat"
var lamp_uses: Array[Interactable]      # lamp switches (floor lamp, bedside lamp, kitchen light)
var lamps: Array[Light3D]               # the matching lights, same order as lamp_uses
var apt_lights: Array[Light3D]          # every light inside 4B (lamps included)
var apt_emissives: Array[StandardMaterial3D]   # lamp shades, fridge light etc., dimmed by set_power
func set_power(on: bool) -> void        # every light in 4B and the corridor off/on (not the street)
var tv_standby: OmniLight3D             # tiny red; stays on when the power is cut
var kettle: Node3D
var mugs: Node3D                        # two mugs on the drying rack, hidden at start
var mirror_fog: MeshInstance3D          # fogged mirror with a heart drawn in it, hidden at start
var shower_wet: Node3D                  # wet tub and curtain drops, hidden at start
var fridge_photo: MeshInstance3D
func set_fridge_photo(defaced: bool) -> void
# The scare pass (docs/SCARE-PASS.md): wave 2's intimate details, hidden or in their first state at start.
var toothbrush2: Node3D                 # a second (dark) toothbrush in her bathroom cup
var toilet_seat: Node3D                 # seat pivot; func set_toilet_seat(up: bool) -> void
var bed_made: Node3D                    # the near half of her bedding as she left it ...
var bed_slept: Node3D                   # ... or turned back with a body's hollow in it (hidden)
var gown_hook: Node3D                   # her dressing gown on the bedroom hook ...
var gown_chair: Node3D                  # ... or folded on the desk chair (hidden)
var hall_coat: Node3D                   # her long dark hooded coat on the hall hook (the hunt's false alarm)
var fridge_door: Node3D                 # fridge door pivot; func set_fridge_ajar(ajar: bool, time := 0.8) -> void
var fridge_light: SpotLight3D           # its inside light spilling out when ajar (with fridge_inner)
var tv_screen: MeshInstance3D           # the living-room TV's picture (hidden; home.gd sets its material)
var tv_glow: OmniLight3D                # the light off the screen (hidden)
var cameras: Array[Node3D]              # [smoke detector, alarm clock, USB charger]
var camera_leds: Array[MeshInstance3D]  # each camera's tiny red LED (emissive)
var camera_uses: Array[Interactable]    # "Cover the camera" (hold 2 s), one per camera
const CAM_LENS := [Vector3(3.6, F + 2.66, -2.0), Vector3(10.66, F + 0.78, -2.95), Vector3(0.06, F + 1.15, -2.4)]
var laptop_screen: MeshInstance3D       # the desk laptop's screen (home.gd sets its texture)
var laptop_use: Interactable
var wardrobe_doors: Array[Node3D]       # door pivots
var wardrobe_use: Interactable          # "Open the closet" (hold 1.5 s)
func open_wardrobe(time := 0.6) -> void
var biscuit: Node3D                     # a stylised dark tabby cat, about 0.45 long, hidden at start
var hide_spots := {}                    # "bed", "tub", "hall_closet", "sofa" -> {
                                        #   "use": Interactable, "pos": Vector3 (player position hidden),
                                        #   "yaw": float, "crouch": bool, "look": Vector3 (where he stands to check) }
var hall_closet_door: Door
var balcony_door: Node3D                # the sliding panel (moves along +X to open)
var balcony_use: Interactable           # "Force the balcony door" (hold 3 s)
func slide_balcony(open: bool, time := 1.2) -> void
const ESCAPE_DOWN := Vector3(9.8, 0.05, 2.0)   # where the fire escape lands on the sidewalk
var patrol_points: Array[Vector3]       # 8 to 10 points inside 4B on the floor
func room_of(p: Vector3) -> String      # "hall", "bath", "closet", "living", "bed", "balcony", "out"
var window_lights: Array[Light3D]       # the street spill lights through 4B's windows (stay on in a power cut)
```

The navigation mesh is baked from `geo` as usual (Level._bake_nav). Interior doorways are open with no door leaves in them, except:
- 4B's front door, which home.gd controls;
- the hall closet door, which is a Door but isn't under `geo`, so it doesn't bake;
- the wardrobe doors.

The navigation mesh must cover the whole of 4B, the corridor, the stairwell and the lobby, so that he can walk from the stairwell to 4B. The bed must leave a gap underneath, without collision there, that the player can crouch into. He doesn't need to path under it.

## Beats (home.gd)

Checkpoints, in order: `c4_start` (street outside the entrance), `c4_home` (inside 4B, door chained), `c4_wrong` (after the wrong details), `c4_hunt` (the lights out), then `c4_end`, which goes to the epilogue.

The story follows DESIGN §7.4 and §7.5. Endings are stored in `Game.flags.ending` ("door", "window", "call"). The epilogue plays inside this level: staged shots, then cards, then credits. After it, go to the main menu.

## Test hooks

- `Game.flags.dev_no_story = true` builds everything and runs no beats. The gallery tool uses it.
- `Game.flags.auto_exit = "door" | "window" | "call"` makes home_auto drive that exit.
- home.gd prints `AUTO`-style progress through a `_log(text)` helper, as the earlier chapters do. The auto tools print `AUTO`.

## Additions for a scary hunt (added after the first draft)

HomeBuild also exposes:

```
var lightning_lights: Array[Light3D]   # cold lights outside the windows; energy 0, shadows on, pulsed by home.gd
var bath_mirror: Node3D                # Mirror (scripts/world/mirror.gd) over the sink, or null if too costly
```

The geometry also has to support the hunt:
- When the power is off, the flat must still be readable from street spill and the TV standby LED.
- A 0.35 m dark gap under the bed, so his shoes are visible from inside it.
- A semi-translucent shower curtain.
- A louvred hall-closet door that she can see out through.
- A 0.6 m crouch gap behind the sofa.
- A long sightline from the bedroom door to the front door.

The hunt itself (home.gd) has to:
- **Make him present before contact:** footsteps, a door creak, then a silhouette.
- **Keep him slow:** he walks at about 1.0–1.3 m/s and is never a sprinter in the flat.
- **Use sound:** a heartbeat by distance, silence drops while he listens, and rare calm subtitled lines.
- **Use the cameras:** live stills on the phone send him toward that room.
- **Make hiding tense:** he pauses beside her spot and she has to hold her breath.
- **Keep the flashlight costly:** 15% battery, and it raises his sight range.
- **Hold back the scares:** 2–3 earned ones, such as him in the mirror during a lightning flash, the phone ringing while she hides, and the closet fake-out.
- **Stay fair:** the first catch is a struggle and the reveal. The second restarts at c4_hunt. chase_assist makes him slower.
