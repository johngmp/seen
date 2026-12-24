# SEEN: visual realism review

What the player sees in every chapter, how comparable games get a realistic look, and what to change, in priority order.

**How this was done** (the renders, four views per checkpoint, are in [visual-review/](visual-review/))
- **Renders:** 48 views, four directions at each of 12 checkpoints across the prologue and all four chapters, taken with `tools/check/tour.tscn`.
- **Code survey:** the lighting, rendering and post-processing settings.
- **Research:** how other games handle this; sources are at the end.

The renders come from a software renderer with no graphics card, so they're a little softer and noisier than a real Mac. Every issue below is about geometry, materials, layout or light placement, which look the same on any machine.

## What already works

- **Subway concourse and train interior:** the best-looking areas, with tiled walls, ducts, ticket gates, signs, patterned seats and grab straps.
- **Street lighting:** sodium lamps with volumetric fog cones, roller shutters, posters and a fire escape.
- **The apartment:** the living room, seen down the hall, reads like a real home: rug, sofa, shelves, lamps and art.
- **The look:** the AgX tonemapping, grain, vignette and auto-exposure give a coherent film-like image.

## Ranked improvements

Effort: **S** about half a day, **M** one to two days, **L** three or more days.

### Tier 1: the biggest visible gains

1. **Reflection probes in every interior (S).**
   - **Problem:** there are none anywhere. Glossy floors, glass, the elevator, the subway floor and the apartment's wood all reflect the dark procedural sky instead of the room, which makes surfaces look flat and "CG".
   - **Fix:** one `ReflectionProbe` per room, updating once (interior ambient where needed).
   - **Payoff:** the cheapest single realism gain available.

2. **Rebuild the four weakest spaces (M each).** These are where the game still looks like a blockout.
   - **Office lobby (Ch1):**
     - The floor is outdoor patio paving; swap it for polished stone or terrazzo.
     - The picture frames are empty black rectangles; put art or building signage in them.
     - Add a directory board, a security desk with monitors, a plant and bench grouping halfway along, ceiling coffers or light fixtures, and a rug at the doors.
     - The room is a long empty box.
   - **Stockroom (Ch2):**
     - It's a bare concrete box with a few cardboard boxes.
     - Add steel shelving racks, a fluorescent fixture with a visible tube, a pallet, a mop bucket, a caged area, safety signage, a wet patch on the floor and a dead light flickering in one corner.
   - **Office floor (Ch1):**
     - The cubicle walls and desks are flat untextured boxes with a foam-like top edge. Add fabric panel textures with aluminium trim and a laminate desk.
     - The mug is a bare cylinder and the plant is crossed cards. Use Poly Haven's potted plants and a real mug.
     - Add keyboards, monitors with lock screens glowing, paper stacks and chairs pushed at angles.
   - **Hall coats and the bed (Ch4):**
     - The coats are extruded slabs and the hat is a blob. Use MakeHuman clothing meshes hung on the hooks.
     - The bed is stacked white boxes. A soft duvet mesh (a subdivided, displaced cloth shape with a fabric normal map), pillows with dents and a folded throw would fix it.

3. **First-person hands holding the phone (M–L).**
   - **Problem:** the phone floats in the middle of the screen as a slab, and its screen is mostly empty black.
   - **Comparable games:** almost every comparable first-person narrative horror game shows the player's hands; Still Wakes the Deep went further and attached the camera to a full body.
   - **Fix:**
     - Hands from the MakeHuman model we already use, gripping the phone, with a thumb that moves on replies.
     - Lower the phone to the lower right with a slight tilt.
     - Fill the screen: a wallpaper behind the thread, and older messages above the new one.
   - **Same fix for Evan:** his gloved hands at the Marlowe Park catch are low-detail black blobs.

4. **Make the rain read as rain (M).**
   - **The road:** it looks dry. Lower its roughness where water pools, use the existing puddle shader along the gutters, and let screen-space reflections plus the new probes pick up the lamps.
   - **Splashes:** small ripple splashes on the road and sidewalk (a second particle system on the ground plane).
   - **The streaks:** shorter, more of them, slightly angled by wind, and brighter only when back-lit by a lamp.
   - **The camera:** drops on the lens when you look up or stand in the open; the existing rain-on-glass shader can be adapted.

5. **The city outside the office windows (S–M).**
   - **Problem:** flat brown slabs with plain white squares for windows. You stare at this view for the whole prologue.
   - **Fix:**
     - Window frames and mullions.
     - Lit rooms with interior depth (a parallax "interior mapping" shader: a cheap, well-known trick).
     - Warm and cold variety, blinds half drawn, the odd TV flicker.
     - Rooftop silhouettes: water towers and antennas with red beacons.

### Tier 2: clear improvements

6. **Better lighting in the interiors (L, the most realistic option).**
   - **Current:** SDFGI only on the High preset; below that, rooms get flat ambient light.
   - **What works best:** Godot's docs are clear that baked lightmaps give the best indirect light and the fewest leaks in mostly static interiors.
   - **The catch:** our levels are built in code when they load, so they can't be baked as they are.
   - **Two options:**
     - **(a) VoxelGI baked at load (M):** one volume per interior (office floor, lobby, apartment, stockroom), baked in a second or two while the screen is black. Soft bounce light everywhere, on every quality setting. It can leak through thin walls, so walls need to be at least one voxel thick.
     - **(b) Save each level as a scene and bake LightmapGI (L):** best quality, but a big pipeline change.
   - **Recommendation:** (a) first.

7. **The darkness in the Chapter 4 hunt needs shape (S–M).**
   - **Problem:** the blackout is an even blue-black and the furniture barely reads.
   - **What works:** shapes you can half-make-out, not uniform dark.
   - **Light to add:**
     - Moonlight bars through the blinds, falling across the floor and bed (a light with a slatted cookie texture and a little volumetric fog).
     - Sodium spill from the street on the ceiling.
     - Standby LEDs on the TV and router.
     - Lightning flashes that throw window-frame shadows.
   - **Also:** fix the dark smudge on the bedroom ceiling.

8. **Upscaling and anti-aliasing (S).**
   - **Current:** the render-resolution setting uses FSR 1, which is soft.
   - **Change:** use FSR 2.2. On Macs, use MetalFX temporal, which Godot supports with the Metal driver, and which Godot 4.7 runs on Metal 4. Either also works as a sharper anti-aliasing at 100% resolution.
   - **Payoff:** cleaner edges and fine detail on the Mac, where most of the testing will happen.

9. **Decals, wear and dirt in the office and street (M).**
   - **Current:** the subway has 12 decals and the apartment 3; the office and street have none.
   - **Add:**
     - Water stains on the ceiling tiles and coffee rings on desks.
     - Scuffed skirting, gum, cigarette butts and oil patches on the sidewalk.
     - Wear on the crosswalk paint, which is spotless bright white everywhere.
     - Grime at the base of walls.
   - **Also:**
     - On some walls the bricks are about twice the real size: halve the texture scale.
     - Upper floors are flat facades: add window sills and ledges for depth.
     - Fix the blank white rectangles floating on several facades (they look like signs with a missing texture).

10. **The outside of the train (S–M).**
    - **Problem:** flat beige panels.
    - **Add:** panel seams, door outlines with rubber seals, a livery stripe, a car number and a logo, a darker underside with bogies, and grime along the bottom.
    - **Inside:** the windows show a static blurred wall. A scrolling tunnel texture with passing lights would sell the motion.

11. **Focus when the phone is up (S).**
    - Blur the background slightly (far depth of field) while reading the phone, the way a real eye refocuses.
    - Cheap, and it makes the phone feel held.

12. **Small realism fixes (S, all together).**
    - The fuse box says "DANGER 230V", a European voltage. A US apartment panel would say 120/240 V, with a breaker layout.
    - The struggle prompt "Mash A / D" is plain white text in the middle of the action. Make it key icons pulsing low on screen with a grip meter.
    - Interaction prompts sit right on the crosshair. Offset them slightly below.

### Tier 3: polish, if there's time

13. **Evan's feet on stairs and slopes (M).** He turns his head to track you, but nothing plants his feet, so they float or sink on the station and apartment stairs. Foot placement (a raycast plus leg adjustment, as the arm already does) fixes it.
14. **Interaction animation (M).** When Nora opens a door, takes a photo or hangs her coat, the camera could lean in and her hand could reach (once hands exist, item 3).
15. **Signs of life (S–M):**
    - Lit apartment windows with silhouettes moving behind blinds.
    - The occasional passing car on the street.
    - Steam from vents (already on the street; add to the office roof view).
16. **Camera lens character (S):** very subtle barrel distortion and lens dirt that catches bright lights. The aim is "real camera" without a full bodycam look, which would clash with the story.

## Suggested order

- **Batch 1:** items 1, 8, 12 and 11 (a day, low risk, visible everywhere).
- **Batch 2:** item 2, the four spaces (biggest "looks finished" gain).
- **Batch 3:** items 4, 5 and 7 (atmosphere).
- **Batch 4:** items 3 and 6 (hands, and bounce lighting).
- **Afterwards:** test everything again and make a new build.

## Status: all items built (visual pass, December 2026)

Renders are in `docs/visual-pass/`.

| # | Item | What was done |
|---|------|---------------|
| 1 | Reflection probes | Placed automatically from the nav mesh (or level seed points) in every space, box-projected per room. |
| 2 | Weak spaces | Lobby (marble, security desk, art, seating, coffered ceiling), cubicles (capped partitions, laminate desks, pedestals, keyboards, padded chairs), stockroom (racking, pallet, cleaning corner, flickering tube), hall coats and the bed (quilted duvet, sheet, pillows, throw). |
| 3 | Hands | Nora's right hand round the phone and Evan's gloved hands in a struggle, both posed cuts of their own models (`tools/make_hand.py`). Phone held lower right with a tilt, a wallpaper behind the thread. |
| 4 | Rain | Wet ground shader with puddles and ripples, lit streaks angled by wind, ground splashes, drops on the lens outdoors. |
| 5 | City view | Towers with lit rooms (mullions, blinds, parallax), setbacks, roof plant and red beacons. |
| 6 | Interior light | VoxelGI bounce light in the 14th floor and flat 4B on High, baked ahead (`tools/check/bake_gi.tscn`, saved in `assets/gi/`). |
| 7 | Hunt darkness | Window light cookies (frame bars, rain runs) on the walls during the blackout. |
| 8 | Upscaling | FSR 2.2 on Windows, MetalFX on Mac. |
| 9 | Wear | Ceiling water stains, coffee drip, carpet traffic paths, grime runs on facades, gum, cigarette ends and oil on the sidewalks, worn crosswalk paint, bricks at real scale, sills and storey ledges. |
| 10 | Train exterior | Brushed stainless, grime, car numbers; tunnel ribs and leak stains (the ride already moves real tunnel geometry past the windows). |
| 11 | Phone focus | Far depth of field while the phone is up. |
| 12 | Small fixes | 120/240 V fuse box, struggle prompt with key icons and a grip meter, interaction prompt below the crosshair. |
| 13 | Evan's feet | `FootPlant`: hips drop for the lower foot, two-bone leg solve onto each step; stride speed checked against the walk cycle. |
| 14 | Interaction | The view leans toward whatever Nora reaches for. |
| 15 | Signs of life | Figures cross some lit windows, their shadows on the blinds; TV flicker; cars and pedestrians already on the street. |
| 16 | Lens | Slight barrel distortion and lens dirt that lights up round bright lamps. |

## Sources

- [Godot docs: Introduction to global illumination (4.7)](https://docs.godotengine.org/en/4.7/tutorials/3d/global_illumination/introduction_to_global_illumination.html)
- [Godot docs: Using Lightmap global illumination (4.7)](https://docs.godotengine.org/en/4.7/tutorials/3d/global_illumination/using_lightmap_gi.html)
- [Godot docs: Resolution scaling](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html)
- [Godot Scaling3DMode reference (MetalFX)](https://straydragon.github.io/godot-csharp-api-doc/4.4-stable/main/Godot.Viewport.Scaling3DModeEnum.html)
- [Godot docs: 3D antialiasing (4.7)](https://docs.godotengine.org/en/4.7/tutorials/3d/3d_antialiasing.html)
- [Godot docs: Internal rendering architecture (4.7), Metal 4](https://docs.godotengine.org/en/4.7/engine_details/architecture/internal_rendering_architecture.html)
- [CG Channel: 5 key features in Godot 4.5 (SMAA, bent normals, specular occlusion)](https://www.cgchannel.com/2025/09/discover-5-key-features-for-cg-artists-in-godot-4-5/)
- [Still Wakes the Deep development diary (full-body camera)](https://stillwakesthedeep.com/?p=242000)
- [Building the Beira D: first-person scale (Cook & Becker)](https://issuu.com/cookandbecker/docs/building_the_beira_d)
- [How Silent Hill: Townfall made a fictional town feel real (PC Gamer)](https://pcgamer.com/games/horror/how-silent-hill-townfalls-developer-created-a-fictional-town-thats-still-real-it-exists-its-there)
- [10 design lessons from 30 years of horror games (Game Developer)](https://gamedeveloper.com/design/10-horror-game-design-tips)
- [How an art team created lived-in scenes (80.lv)](https://80.lv/articles/how-an-art-team-created-lived-in-scenes-for-a-detective-game)
- [Environmental Narrative: Your World is Your Story (GDC Vault)](https://gdcvault.com/play/1012712/Environmental-Narrative-Your-World-is)
- [Horror game animations: creating atmosphere through movement (MoCap Online)](https://mocaponline.com/blogs/mocap-news/horror-game-animations)
- [Unrecord-style bodycam effect tutorial (80.lv)](https://80.lv/articles/tutorial-setting-up-an-unrecord-style-bodycam-effect-in-ue5)
