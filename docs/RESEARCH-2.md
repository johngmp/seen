# SEEN — research round 2: what other horror games do, and what SEEN takes from it

Five research passes ran in parallel: stalker AI and chases; atmosphere and set dressing;
sound; phone, interface and player feel; rendering in Godot. The network in the build session
blocked most sites, so the findings come from search-result summaries of developer talks,
interviews, reviews and Godot's own documentation (read from its GitHub source). Ideas marked
*(own)* are extrapolations for SEEN, not features of a cited game.

Status: **Done** = in the game now. **Ch3/Ch4/Polish** = planned for that stage.

## The ranked list

| # | Idea | Where it comes from | Status |
|---|---|---|---|
| 1 | **A director with a tension gauge that forces the stalker to back off** after a peak, so fear has relief and the next build-up lands harder. | Alien: Isolation's "menace gauge"; Left 4 Dead's Build Up / Peak / Relax | Done (director `menace` + backoff); tune in Polish |
| 2 | **Only cheat when unseen.** Teleport, speed up or vanish only outside the main view *and* the front-camera view. | RE2 Remake's Mr. X (faster off-screen); Alien: Isolation | Done (`is_seen_by` checks); extend to the front camera in Ch3 |
| 3 | **Footsteps behind her that match her pace**, with one extra step after she stops. | RE2's signature footsteps; the walking-home trope | Done (Ch2 echo steps) |
| 4 | **He sends a photo taken from where he is right now.** The player can turn and find the spot. | *(own)*, after Parasocial and Sara Is Missing | **Done** (Ch2, rendered live from across the road) |
| 5 | **He was there all along.** Hide him in the background early; reveal his photos of those moments later. | Fears to Fathom; Almost Home Now | Partly (office photo); Ch4 gallery reveal |
| 6 | **Light only from real sources, in pools with dark gaps** he can cross. | Alien: Isolation; ASC lighting notes; Silent Hill 2 remake | Done (light zones, sodium pools) |
| 7 | **Motion-sensor light zones**; a zone clicking on by itself means someone else is there. | *(own)*, after Visage | Done (Ch1 light zones) |
| 8 | **Uniform rooms with one deviation.** One chair in the open plan is turned to face Nora's. | Control's secretarial pool; liminal-space writing | **Done** |
| 9 | **Storytelling details.** Notices that show the institution, and wet prints that aren't hers crossing the lobby to the lifts. | Smith & Worch, "What Happened Here?"; Gone Home; Control | **Done** (evacuation map, food notice, clear-desk notice, CCTV sign, the slogan "We're always looking out for you", wet prints) |
| 10 | **Weather heard through glass.** Rain, traffic and thunder go through a muffled "Exterior" bus indoors. | The Last of Us occlusion; SOMA's room system | **Done** (office, shop, station) |
| 11 | **Silence before a peak.** Duck the ambience 1–3 s before key beats. | Alien: Isolation ("no wall-to-wall music") | Done (`duck_all`); more beats in Polish |
| 12 | **A limiter on the master bus** so stingers, thunder and rain never clip together. | Mixing practice (Dead Space 3 talk) | **Done** |
| 13 | **Wet roads that streak light** towards the viewer under every lamp and sign. | Lagarde (fxguide) on wet environments | **Done** (camera-facing streaks) |
| 14 | **Volumetric "wet air"** so lamps throw cones through the rain. | Godot volumetric fog docs; Silent Hill 2 remake | **Done** (street, Medium/High quality) |
| 15 | **Distant windows that don't shimmer**, with blinds and the odd TV flicker. | Shamus Young's procedural city; Godot skyline shaders | **Done** |
| 16 | **Brightness check on first launch.** | Accessibility practice; every dark horror game | **Done** (plus a Settings slider) |
| 17 | **Hiding with held breath**, where panic is the danger and a "Stay Calm" alternative exists. | Alien: Isolation lockers; Until Dawn "Don't Move"; Clock Tower 3 | Ch4 (apartment wardrobe) |
| 18 | **The phone can give her away**: a buzz or ringtone while hiding; a Do Not Disturb choice. | Alien: Isolation's motion tracker | Ch3 (platform) and Ch4 |
| 19 | **Photo quality matters**: framing, blur and distance grade each evidence photo. | Phasmophobia; Fatal Frame | Polish |
| 20 | **Endings driven by evidence**, with the missing categories shown at the end. | Simulacra; Sara Is Missing | Ch4 |
| 21 | **Changes behind her back** when she isn't looking (a door ajar, a moved mug). | Layers of Fear; The Exit 8 | Ch4 (apartment) |
| 22 | **A pool of random "being watched" events** with cooldowns, so replays differ. | The Mortuary Assistant | Polish |
| 23 | **People and light keep him back** — until the rule breaks (the last passenger gets off). | *(own)* | Ch2 teaches it; Ch3 breaks it |
| 24 | **Texting that behaves like real texting**: typing bubbles that stop and start, drafts she deletes, "Read" on a message she never opened. | Mr. Robot: 1.51exfiltrati0n; Emily Is Away | Partly; more in Ch3–4 |
| 25 | **Comfort and content options**: jump-scare intensity, motion-sickness preset, reduced flashing, captions with direction. | Alan Wake 2 patch; Xbox Accessibility Guidelines 104/117/118; TLOU2 | Partly (stinger volume, photosensitivity, captions); rest in Polish |
| 26 | **Pre-compile shaders at export** so a jump scare never hitches. | Godot 4.5+ shader baker | Polish (needs testing with the headless exporter) |
| 27 | **Decals** for leaks, stains, graffiti and wet patches. | Godot decal docs | Blocked: the CC0 decal library's download host isn't allowed in this session |

## Notes kept for later

- **Chases:** keep each to 30–60 s, guide with light (a lit sign, a green subway entrance), let
  branching routes rejoin (Outlast 2). Start the chase music a beat after the chase starts.
- **Stalker tiers only go up within a chapter:** watching → following → closing in (Dead by
  Daylight's Myers).
- **His sound:** one recognisable footstep timbre; later, a stranger with the same click as a
  false alarm.
- **Sound sources:** pimoroni/fx-sounds (CC0 synthesised rain, sirens, traffic) and the CC0
  parts of Robj1925/free-sfx-library are reachable from GitHub. The Meta Oculus Audio Pack is
  CC BY 4.0 and would need a credit.
- **Rendering not yet used:** interior-mapped windows on nearby buildings
  (Rytelier/Godot-4-interior-mapping-shader-no-cubemap, MIT), rain splashes from particle
  collisions, refracting drops on the office glass, a LUT grade per chapter, AreaLight3D for one
  or two office panels, Basis Universal textures to shrink the download.
