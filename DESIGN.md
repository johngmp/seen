# SEEN: Story and Design Document (v2)

*First-person psychological horror · Godot 4 · about 60 minutes · Windows (Mac and Linux possible)*
*Working title: **SEEN**, after the "Seen" read receipt that starts the night.*

> **Content note (shown before the game starts):** SEEN depicts stalking, covert surveillance (spyware and hidden cameras), home intrusion, threat of violence, and sudden loud scares. It contains no sexual violence and no gore. A "Support" page in the main menu lists stalking and domestic-violence helplines.

---

## Contents
1. One-page summary
2. Design pillars
3. Research → design rules
4. Characters
5. The clue trail (fair-play mystery)
6. Runtime and tension plan (60 minutes)
7. Chapter-by-chapter beat sheets
8. Phone message script
9. The stalker: AI specification
10. The player: controls and numbers
11. Getting caught, checkpoints and retries
12. Sound design
13. Visual design
14. Accessibility, options and responsible handling
15. Asset manifest
16. Build plan, scope control and risks
17. Sources

---

## 1. One-page summary

**Premise.** Nora Vale, 27, a junior claims analyst, works late on a rainy Friday in November. Over one night, from 9:58 PM to just before midnight, she tries to get from her office to her apartment while a man in a grey coat follows her. He has been watching her for three weeks through spyware on her laptop and phone. Tonight he stops hiding.

**Player fantasy.** *Not* power. It's the feeling of walking home at night and being sure someone is behind you, then finding out you were right.

**What makes it different:**
- **No monsters.** Everyday places (an office, a street, a train, an apartment) get slowly wrong.
- **The phone is both your tool and your enemy.** Flashlight, texts and a front camera to look behind you. In the last chapter it turns against you, because he controls it.
- **A stalker who walks.** He almost never runs. He's just always a little closer than last time.
- **A fair mystery.** Every clue to his identity is in Chapter 1, in plain sight.
- **Home is the scariest level**, and it changes the rules instead of just turning up the difficulty.

**Shape:** Prologue (2 min) → Overtime, office (15) → The Walk, street (13) → Last Train, subway (12) → Home, apartment (16) → Epilogue (2). Three endings, plus an epilogue that changes depending on how much evidence the player collected.

---

## 2. Design pillars

Every feature has to serve at least one of these. If it serves none, cut it.

1. **"Was that him?"** Doubt is scarier than certainty. Most sightings are brief, far away and deniable.
2. **The ordinary turns.** Start normal, change one detail at a time.
3. **Nowhere is safe.** Each "safe place" is broken once you've relaxed in it.
4. **Vulnerable, never helpless.** No combat, but always a choice: run, hide, look, or don't look.
5. **Fair and grounded.** Everything that happens could happen in real life, and the twist can be solved.

---

## 3. Research → design rules

| # | Finding | Source | Rule in SEEN |
|---|---|---|---|
| 1 | Horror works when the moment-to-moment play is tense. | Silent Hill f, GDC | Every chapter has a simple, ordinary goal that the stalker gets in the way of. |
| 2 | Build tension slowly, release it in short incomplete bursts, and repeat. Constant build with no release flattens it. | Game Developer, tension articles | Each chapter has 3–4 tension "waves" (§6). Every wave ends in a release (a safe room, a joke text, music dropping out) before the next one starts. |
| 3 | Ordinary places that get odd, detail by detail, are scarier than classic haunted houses. | *The Convenience Store*, *Mouthwashing*, P.T. analysis | Spaces are revisited and **changed** (P.T.'s "repetition with change"). Nora's desk changes each time she comes back to it, and so do the rooms of her apartment. |
| 4 | Betray the player's trust. | FAITH, GDC | Each safe place (security desk, store, home) gets broken once. |
| 5 | Terrify, don't terrorize. | Saturnalia, GDC | Chases last 45–90 seconds. Restarts take under 5 seconds and start no more than 60 seconds back. |
| 6 | Chases work best unannounced, with escape routes closing as you run. | Outlast 2 | Chases start from calm moments. At least one planned route closes in each chase. |
| 7 | A director that always knows where the player is, and tells the enemy when to push and when to back off, keeps tension high but not maxed out. | Alien: Isolation AI | The **Watcher Director** has a menace gauge and backs him off when it gets too high (§9). |
| 8 | Scripted chases go stale on repeat, and AI chases are harder to build. | Frictional Games | Set pieces are scripted and pursuit is driven by AI. On a retry the director changes the details. |
| 9 | Each death makes a scare weaker and replaces fear with frustration. | PC Gamer, Dread Central | **The first time he catches you in a chase, you struggle free** and run on, hurt (§11). Only a second catch restarts. |
| 10 | Slow, relentless pursuers are frightening because they never stop. In *It Follows*, any walking extra could be the monster. | BFI and NPR on *It Follows*, *Halloween* | He walks. Background pedestrians wear similar coats. He appears in the background long before he does anything. |
| 11 | Gaze mechanics: something that moves only when you're not looking makes looking away a cost. | SCP-style gaze games | The train carriage (Chapter 3). He moves when you look away. |
| 12 | Silence used sparingly is scarier than noise. Don't let the sound become predictable. Music reacts to danger ("fear emitters"). | Dead Space audio, Silent Hill 2 | Silence is a planned cue before key scares. Music intensity follows his distance and line of sight. Sound variations are randomized (§12). |
| 13 | Hiding spots that are always safe feel fake ("why wouldn't he check the closet?"). | Hiding-mechanic critiques | **He checks a hiding spot if he saw you go in.** You have to break line of sight first. |
| 14 | Horror loses steam in the back half. Escalation means *new rules*, not more difficulty. Giving the player new power kills fear. | "Back Half Problems of Horror Design" | Chapter 4 changes the rules: he's inside, the power is off, and **he takes over your phone**. The player gains nothing new. They lose things. |
| 15 | Real stalkers often reveal surveillance by mentioning things they shouldn't know. | Malwarebytes and FTC stalkerware guidance | His texts quote Nora's private conversations back to her. |
| 16 | Too many notes pull players out. Clues need reinforcing or players miss them. | Environmental storytelling critiques | Few notes, all in-world (sticky notes, texts, an IT ticket). Every key clue is shown twice. |
| 17 | Content warnings should name the actual themes and point to support. | ACM Games, Xbox Accessibility Guideline 123 | A specific content note and a Support page (§14). |

---

## 4. Characters

### Nora Vale (the player)
- 27, a junior claims analyst at Halvorsen & Pike Insurance. She moved to the city 8 months ago.
- Practical, dry humour, a bit tired. She overworks because she's new and wants to prove herself.
- Lives alone in a 4th-floor walk-up at 31 Marlowe Court with her cat, **Biscuit**.
- We never see her face (except in his photos). Her voice comes through her texts and short whispered lines (optional and subtitled).
- **Arc:** at the start, she explains everything away ("It's just the motion sensors"). By the end she acts: she gathers evidence, blinds his cameras and chooses how to escape.

### The Man in the Grey Coat / Evan Marsh
- Tall, in a long rain-dark grey wool coat with the hood up or a flat cap, face always in shadow. Gloved hands.
- **Real identity:** Evan Marsh, 34, IT support on the 12th floor. Friendly, forgettable, helpful. Three weeks ago he "fixed" Nora's slow laptop (ticket #4471) and quietly installed a remote-access tool. He has read her messages, watched through her webcam, cloned her phone backups and learned her commute.
- **How he thinks** (this drives his behaviour, but he never explains it in a monologue): he believes he and Nora have a "connection" and that she owes him for his help. He sees himself as her protector. He never shouts. He talks to her calmly, as if this is normal, which is the scariest thing about him.
- **Rules for showing him:**
  - For most of the game he's a silhouette, a reflection, or a shape at the edge of light.
  - He walks at a steady, slightly-too-slow pace. He runs only during chases.
  - He's never seen arriving or leaving. He's there, and then he isn't.
  - His face is seen exactly once, in Chapter 4.

### Jess Vale (sister)
- 31, a nurse, lives two hours away. She's only ever on the phone.
- Warm, funny, protective. Her texts are the game's emotional release valve.
- He impersonates her once, from a spoofed number.

### Supporting cast (seen briefly)
- **Marcus,** the night security guard. Never seen. His jacket is on the chair and his coffee is warm. In the evidence epilogue we learn Evan sent him home with a fake "shift cancelled" email.
- **Mrs. Okafor,** the store clerk. Tired, kind, has seen the man in the grey coat "around here lately."
- **Mr. Lindqvist,** Nora's neighbour in 4C. Elderly. Only a voice through his door, and a light under it.
- **Biscuit,** the cat. Alive and well at the end (always).

---

## 5. The clue trail (fair-play mystery)

The player can name Evan before the reveal if they pay attention. Each key clue appears twice. The "Evidence" column tracks what the player has collected, which changes the epilogue (§7.6).

| # | Clue | Where (first) | Reinforced (second) | What it means | Evidence? |
|---|---|---|---|---|---|
| 1 | Sticky note on her laptop: "Ticket #4471 resolved, all good now! — E." | Chapter 1, her desk | Chapter 4: the same ticket number in the name of the remote session on her home laptop | He installed something on her laptop | ✔ (photograph it) |
| 2 | Webcam light comes on by itself, with a popup: "Remote support session active" | Chapter 1, her desk | Chapter 4, home laptop | He's watching through her camera | ✔ |
| 3 | The elevator stops on 12 by itself | Chapter 1 | Chapter 1 office directory: "12: IT Services" | He works on 12 | — |
| 4 | Staff photo board by the elevator: "IT Services team." One face is scratched out, and the name tag underneath reads "E. Marsh" | Chapter 1 elevator lobby | — | Evan has been hiding his face | ✔ |
| 5 | The guard's monitor shows an email: "Marcus, your shift tonight is cancelled. — Facilities," sent from an IT admin account | Chapter 1 security desk | — | Someone inside the company got the guard out of the way | ✔ |
| 6 | His texts quote Nora's private messages to Jess | Chapter 2 onward | Chapter 4 laptop folder | He's reading her messages | — |
| 7 | "Jess" text from a slightly wrong number | Chapter 2 | Chapter 4: the same number in his phone contacts | He's impersonating people | ✔ (screenshot) |
| 8 | Lanyard dropped at the station turnstiles: "Halvorsen & Pike, Staff," no name, the photo torn off | Chapter 3 | — | The stalker works in her building | ✔ |
| 9 | Hidden camera in her apartment's smoke detector | Chapter 4 | Laptop folder with stills from that angle | He's been inside before | ✔ |
| 10 | "NORA" folder on her home laptop | Chapter 4 | — | Weeks of photos, all the proof | ✔ |
| 11 | "Seen 11:42 PM" receipt at 9:58 PM | Prologue | Chapter 4: lights out at exactly 11:42 | He controls her phone and planned the night | — |

**Evidence score:** 8 items can be collected (photograph with the phone camera, or screenshot). 5 or more counts as "strong evidence" in the epilogue. Clues 1, 2, 9 and 10 are on the main path, so a player who photographs everything they're shown gets 4. Reaching 5 takes at least one optional find.

---

## 6. Runtime and tension plan (60 minutes)

### Time budget
| Section | Target time | Waves | Chases | Safe rooms |
|---|---|---|---|---|
| Prologue: "Seen" | 2:00 | — | 0 | — |
| Chapter 1: Overtime (office) | 15:00 | 4 | 0 (one short escape) | Kitchenette |
| Chapter 2: The Walk (street) | 13:00 | 3 | 1 (60–75 s) | Convenience store |
| Chapter 3: Last Train (subway) | 12:00 | 3 | 1 (75–90 s) | Train carriage (until it isn't) |
| Chapter 4: Home (apartment) | 16:00 | 3 | Final hunt (3–5 min, broken into parts) | The apartment (until it isn't) |
| Epilogue: "Read" | 2:00 | — | 0 | — |
| **Total** | **60:00** | 13 | 3 | |

(Players who explore and collect all the evidence: about 70–75 minutes. Players who rush: about 45.)

### In-story clock (shown on Nora's phone)
Story time runs faster than play time between chapters. The phone clock always shows these times, so the night stays consistent.

| Moment | Phone clock |
|---|---|
| Prologue texts | 9:51–9:58 PM |
| Chapter 1 start / printer photo / CCTV / leaves the lobby | 9:58 / 10:09 / 10:17 / 10:31 PM |
| Chapter 2 start / store / Chase 1 | 10:38 / 10:44 / 10:53 PM |
| Chapter 3 platform / train / Marlowe Park | 11:02 / 11:09 / 11:21 PM |
| Chapter 4 lobby / home / wrong details / **lights out** | 11:31 / 11:34 / 11:40 / **11:42 PM** |
| Police arrive (all endings) | 11:51 PM |

### Tension curve (target)
```
Tension
 10 |                                                         ##
  9 |                                                    #   ####
  8 |                                   ##              ##  ##  #
  7 |                       ##         ####       #    ##  #     #
  6 |              #       ####    #  ##  #     ### #  #          #
  5 |         #   ###    ##    #  ### #    #   #   # #            #
  4 |    #   ### #   #  #       ##   #      # #     #              #
  3 |   ### #   #     ##                     #                      #
  2 | ##   #                                                         #
  1 |#                                                                ##
    +-----------------------------------------------------------------------
     P |  Ch1 Office (15) | Ch2 Street (13) | Ch3 Subway (12) | Ch4 Home (16) |E
```
Every peak is higher than the one before, and every trough stays above the previous trough. The lowest point after the prologue is the "false safety" in Chapter 4, which is deliberate: it's the biggest release before the biggest peak.

---

## 7. Chapter-by-chapter beat sheets

Times are cumulative minutes within each chapter. **Director** means the Watcher Director's mode (§9). **Checkpoint** means an autosave.

### 7.0 Prologue: "Seen" (0:00–2:00)

Black screen. A phone vibrates on a desk. The view fades up on Nora's phone in her hand, in first person, in the dark office.

| Time | Beat |
|---|---|
| 0:00 | A text thread with Jess (§8). Jess: "Still at work?? It's Friday." Nora: "Q4 report. Last one I swear." Jess: "Don't take the shortcut home. Love you." |
| 0:40 | Nora sends a heart. *The player learns to scroll and reply (two set replies).* |
| 1:00 | A new message from **Unknown**: a photo of the Halvorsen & Pike tower from the street below, in the rain. One lit window on the 14th floor is circled in red. |
| 1:20 | Nora: "who is this?" The message status changes to **Seen**, timestamped **11:42 PM**. The phone clock reads 9:58 PM. *(He controls her phone and set the timestamp to the moment he plans to be with her. It pays off in Chapter 4, when every light in her apartment goes out at exactly 11:42 PM.)* |
| 1:40 | Phone lowers. Title card: **SEEN**. |
| 2:00 | Chapter 1 starts. **Checkpoint.** |

### 7.1 Chapter 1: "Overtime" (office, 15 min)

**Goal (shown in Nora's to-do note):** ☐ Finish Q4 report ☐ Print it ☐ Leave it on Dana's desk ☐ Go home.

**Layout: 14th floor, Halvorsen & Pike**
```
 [Elevators + Lobby]---[Staff photo board]
        |
 [Reception]--[Glass meeting rooms x3]------------[Dana's corner office]
        |                                                  |
 [Open-plan: 4 cubicle pods, 6 light zones A–F]-----------+
        |                 |
 [Kitchenette]     [Copier room]---[Supply closet]
        |
 [Fire stairs] → (down to 13: security desk + CCTV)
```
- **Light zones A–F:** each zone's ceiling lights switch off after 25 seconds with no movement in it, with a "tick" sound and a fade. Moving in a zone turns it back on. Nora's desk is in zone C.
- **Rain** streaks the floor-to-ceiling windows. City lights below.

**Wave 1: Normal (0:00–3:30). Director: Absent.**
- 0:00 Nora at her desk. The laptop shows the report at 94%. **Interaction tutorial:** "Finish the report" is a hold-to-type prompt with a progress bar. The ambient sound is air-con hum, rain and a far-off vending machine.
- 0:30 The desk invites a look: the Jess photo, a cold coffee, and **Clue 1**, the sticky note ("Ticket #4471 resolved...").
- 1:30 The report finishes. "Sending to printer..." The printer is in the copier room.
- 2:00 Walking there teaches light zones. Behind her, zone C's lights go off on their own timer. *Teaches the rule.*
- 2:45 Copier room: the printer's out of paper. Get paper from the supply closet next door. *Teaches drawers and doors.*
- 3:30 Printing.

**Wave 2: Odd (3:30–7:00). Director: Glimpse (distant only).**
- 3:30 While it prints, **zone F, at the far end of the floor, switches ON.** Nobody's there. Nora (whisper, optional): "...Hello?"
- 4:15 If she goes to look: zone F is empty, but a chair in pod F is still slowly turning. If she doesn't: zone F switches off again.
- 5:00 Back at the printer, the last page comes out: **a photo of Nora, from behind, at her desk, lit by her laptop. Tonight.** A silent beat, then a low drone rises. *First real scare, with no jump scare.*
- 5:30 Back at her desk, **her chair now faces outward, toward the room.** (Repetition with change.) **Clue 2:** the webcam light is on, with a popup: "Remote support session active." It closes itself.
- 6:00 A text from Unknown: "You look tired. You should go home." **Checkpoint.**
- 6:30 **Release:** the kitchenette is the safe room. Warm light, a fridge hum, a radio playing quietly. Jess texts a dumb cat meme. (Both are optional, to give the player a breath.)

**Wave 3: Proof (7:00–11:00). Director: Glimpse → Shadowing.**
- 7:00 Nora decides to find the guard. The elevator is "out of service" (a sign on the lobby screen, which, like the building's other systems, is run by IT), so she takes the fire stairs down to 13.
- 7:45 The stairwell: concrete, a green exit light, her footsteps echoing. One flight up, a door clicks shut. Silence.
- 8:30 **Security desk on 13:** Marcus's jacket is on the chair and his coffee is warm (steam). **Clue 5** is on his screen (the "shift cancelled" email). CCTV monitors show 6 camera feeds.
- 9:00 Feed 4 shows **her floor, zone C: a figure in a grey coat stands at her desk, in the dark, looking down at her laptop.** The player can zoom in. On zoom-in, he slowly looks up **at the camera.** Feed 4 cuts to static.
- 9:30 The player runs back up the stairs, sure he's right there. **Nothing chases.** That's deliberate: the panic comes entirely from the player, which makes the real chases later hit harder.
- 10:15 Zone C: empty. **Her photo of Jess is face down.** The report she printed is gone from her desk. Her laptop shows a new wallpaper: the photo of her from behind.
- 11:00 **Checkpoint.** Nora's to-do note updates: ☐ ~~Leave it on Dana's desk~~ → ☐ **Get out.**

**Wave 4: The Elevator (11:00–15:00). Director: Approach (scripted).**
- 11:00 Now the elevator works ("out of service" sign gone). The elevator lobby has the staff photo board, **Clue 4** (scratched-out face, "E. Marsh"), and the floor directory, **Clue 3** ("12: IT Services").
- 11:45 Inside the elevator: she presses L. The doors close. Soft music plays.
- 12:15 The display goes 14 → 13 → **12. DING.** The doors open onto a dark corridor on 12. The far-end light is on. **He stands under it,** facing her, 20 metres away. He doesn't move. Silence. The music has stopped.
- 12:30 **Player choice (hold "Close door"):**
  - Hold within 3 seconds: the doors close slowly as he starts walking. He reaches the gap just as they shut. A thud on the doors. The elevator moves on.
  - Don't: he walks the full 20 metres. Holding "Close door" still works until he's 3 metres away. If he reaches the doors, it counts as a **catch** (§11) and you struggle free as the doors close.
- 13:30 The lobby. Bright marble, the revolving door, rain outside. Nobody at the front desk.
- 14:30 Text from Unknown: "**Jess is right. Don't take the shortcut.**" *(He quotes her private text: Clue 6.)*
- 15:00 Out into the rain. **Checkpoint. Chapter end.**

**Learned in Chapter 1:** walk, look, interact, hold-to-do, the phone (texts, flashlight), light zones, the "close door" pressure choice, reading clues, taking evidence photos.

### 7.2 Chapter 2: "The Walk" (street, 13 min)

**Goal:** walk four blocks to Halden Street station.

**Layout: Arbor Street → Halden Street**
```
 [H&P Tower]--Block 1--[Bus shelter]--Block 2--[Convenience store "Halden Mart 24"]--Block 3--+
                                         |                                                    |
                                   [Alley shortcut] ------------------------------------> [Loading bay/fenced lot]
                                                                                              |
                                                                     [Scaffolding] → [Halden St. station steps]
```
- A wet street with sodium streetlights, puddles that reflect, steam from grates, closed shops with roller shutters, parked covered cars, a bus-shelter advert screen and distant sirens. **3–4 background pedestrians**, some in similar dark coats (*It Follows* rule).

**New mechanic: phone front camera ("Selfie view").** Raise the phone and switch to the front camera to see behind you in a small, grainy, low-light image, without turning around. Turning around for real is faster but loud (your footsteps scuff) and he notices. **The front camera is the core tool of this chapter.**

**Wave 1: Footsteps (0:00–4:00). Director: Shadowing.**
- 0:00 Rain and city noise. Text from Jess: "Home yet?" Nora: "Walking to the train now."
- 0:45 Footsteps behind her, in step with hers. **When she stops, they stop**, half a beat late. *Teaches the stop-and-listen check.*
- 1:30 Selfie-view tutorial prompt. The front camera shows... a pedestrian far behind, under an umbrella. Normal. Maybe.
- 2:30 **Reflection:** in the window of a closed bridal shop, he stands across the street. Turning around shows nobody, just a bus passing between them.
- 3:15 Bus shelter: the advert screen glitches and shows, for 6 frames, the photo of Nora from Chapter 1. Then back to a perfume advert.
- 4:00 **Checkpoint.**

**Wave 2: The Choice and the Store (4:00–9:30). Director: Glimpse ↔ Shadowing.**
- 4:00 **The alley shortcut:** a dark gap between buildings, with a sign: "Halden St. Station, shortcut." Jess said don't.
  - **Alley (faster, darker):** 90 seconds of near-darkness, flashlight only. A rat scurries (Poly Haven "Street Rat"). A bin lid falls. At the far end, his silhouette crosses the alley mouth, left to right, without looking. Exits straight to the loading bay (skips the store). Director tension +2.
  - **Main street (longer, lit):** continues to the convenience store.
  - **Both routes lead to the Chase 1 start**, so the content cost is low.
- 5:00 **Halden Mart 24 (safe room):** bright fluorescents, a cheesy radio jingle, the hum of the drinks fridge. **Mrs. Okafor**, the clerk, without looking up: "Raining cats and dogs, huh." Then: "**Your friend's been waiting out there for you, love. Grey coat? He's been around here a lot lately.**"
- 6:00 Through the shop window: across the street under a streetlight, **he stands facing the store.** Still, in the rain. The player can watch him. Every time a car passes between them, he's still there.
- 7:00 Text from "**Jess**" (actually +1 555 0143, where real Jess is 555 0134): "**Babe I'm outside your building, where are you??**" Inspecting the contact shows the wrong number. Screenshot it for **Clue 7**. *(On the alley route, this text arrives in the loading bay instead, so no route misses the clue.)*
- 7:45 Nora (whisper): "Jess is two hours away..." Mrs. Okafor: "There's a back door, through the stockroom. Go on."
- 8:30 Stockroom: cardboard boxes, a mop bucket, a buzzing light. The back door opens into a loading bay. **Checkpoint.**

**Wave 3: Chase 1 (9:30–13:00). Director: Chase (scripted + AI).**
- 9:30 The loading bay is quiet. Rain on a corrugated roof. Selfie view: empty. *(Calm before. Silence cue.)*
- 10:00 **He steps out from behind a truck, 8 metres ahead.** He was waiting at the exit she was sent to. **CHASE.** Music hits.
- Route: fenced lot → under the scaffolding → round the corner → station steps.
  - **Route closing 1:** the gate in the fence is chained. Go through the gap in the fence instead (crouch).
  - **Route closing 2:** a roller shutter comes down on the shortcut through a bike shop's passageway, so she has to go the long way, under the scaffolding.
  - **Scaffolding:** knock down a stack of planks behind you (interact) to slow him for 2 seconds.
- 11:15 Station steps. She runs down. He stops at the top and doesn't follow. He just watches her go.
- 12:00 At the bottom, catching her breath, a text from Unknown: "**Run faster next time.**"
- 13:00 **Checkpoint. Chapter end.**

### 7.3 Chapter 3: "Last Train" (subway, 12 min)

**Goal:** catch the last train home (Line 2 to Marlowe Park).

**Layout: Halden Street station**
```
 [Steps] → [Ticket hall: machines, 4 turnstiles, a closed kiosk] → [Escalators (one broken)] →
 [Platform 1 (hers)] ←track→ [Platform 2 (opposite)] → Train: [Car 1][Car 2][Car 3]
```
- White tile, harsh fluorescents (some flickering), a departures board, wind from the tunnel before trains, posters, a bench. Train cars: seats down both sides, poles, a **window in each connecting door** between cars.

**Wave 1: The Platform (0:00–4:30). Director: Glimpse.**
- 0:00 Ticket hall. Tap through the turnstiles (sound and light). **Clue 8:** a lanyard dropped by one turnstile, "Halvorsen & Pike, Staff," photo torn off.
- 1:00 The escalator down. The broken one beside it is a fixed staircase, unlit.
- 2:00 Platform 1. The board reads: "**Last train: 6 min.**" Six minutes of quiet, a long breath of tension and release.
- 2:30 **On Platform 2, opposite, a man stands facing the wall**, perfectly still. Too far to see clearly.
- 3:30 A train arrives on Platform 2 and blocks the view. Noise, wind. **When it leaves, he's gone.** Where did he go?
- 4:00 Text from Jess (the real one): "Call me when you're home ok? Love u." Release.
- 4:30 Her train arrives. **Checkpoint.**

**Wave 2: The Carriage (4:30–9:30). Director: Gaze mode (special).**
- 4:30 Car 3, at the back. Empty except for her. She sits (automatic, seated view).
- 5:00 The train moves. The view can look around freely, out of the windows and down the car.
- 5:30 Through the connecting-door window into Car 2, a figure sits at the far end. Grey coat.
- **Gaze rule:** each time the train goes through a tunnel section (every 25–40 seconds), the lights flicker for 1 second. **If the player isn't looking at the connecting door when the lights flicker, he moves one row closer.** If they are looking, he stays. Four rows to the door.
- **The cost of looking:** the PA system is broken (crackling, unreadable), so **the next stop only shows on the display above the doors on the opposite side**. The player must look away to check it, then press "Stand" when it reads Marlowe Park (3 tunnels in). **Missing the stop costs two extra tunnels** (the train goes one stop further and comes back), which gives him two more chances to move. In the middle of the ride, Jess calls. Answering means looking down at the phone for a few seconds (optional, but it's her sister, and the call is a warm 10-second release: "You're on the train? Good. Text me.").
- If he reaches the door: **the connecting door slides open.** A catch (§11). She stumbles out at the next station: a mini-chase variant back to the same train, two cars further up. Fair, scary, and no full restart.
- 8:45 "**Next stop: Marlowe Park.**" Doors open. **Through the window, he stands up too.** **Checkpoint.**

**Wave 3: Chase 2 (9:30–12:00). Director: Chase.**
- 9:30 Off the train at Marlowe Park station (a smaller, older, darker version of the station layout, reusing parts). **CHASE**, and he's closer than in Chase 1 (5 metres).
- **Route closing:** her exit turnstile is jammed. Vault it (hold, 1 second, slow).
- Up the **broken escalator** (no power, stairs, slower).
- At the top: a newsstand and street exit. **Losing him:** break line of sight, hide behind the newsstand, and **hold your breath** while his footsteps pass.
- 11:30 Silence. Rain. Her building is across the road: **31 Marlowe Court.** Lights in the windows.
- 12:00 **Checkpoint. Chapter end.**

### 7.4 Chapter 4: "Home" (apartment, 16 min)

**The rule change** (back-half escalation): the stalker isn't following anymore. **He's already inside.** For the first time the player is *the one who is late*. The power fails. **The phone, her tool so far, gets taken over:** the flashlight turns off remotely, she gets a loud ringtone at the worst moment, and messages show live stills of where she is hiding. To fight back she has to **find and cover his hidden cameras** and **silence the phone.** She gains nothing. She loses her tools one by one.

**Layout: 31 Marlowe Court**
```
 Building: [Lobby: mailboxes, broken elevator] → [Stairwell, floors 1–4] → [4th-floor hallway: 4A–4D]
 Apartment 4B:
   [Front door + chain] → [Hallway: coat hooks, fuse box]
        ├─ [Kitchen/living room: sofa, TV, dining table, kettle, fridge, window]
        ├─ [Bathroom: mirror, shower curtain]
        ├─ [Bedroom: bed, nightstand, CLOSET, desk + laptop] → [Balcony → fire escape]
        └─ [Hall closet]
 Hidden cameras: smoke detector (living room), the alarm clock (bedroom), and a USB charger (kitchen).
```

**Wave 1: False Safety (0:00–5:00). Director: Absent (truly).**
- 0:00 Lobby. A buzzing light, mailboxes. **A note in her mailbox,** printed: "**FOUND: Is this your cat? Don't worry, I'm keeping him safe for you.**" with **a photo of Biscuit**, taken inside her apartment. *A dread hook: she'll tell herself it's a neighbour's joke. It's also a promise of where Biscuit will be.*
- 0:45 The elevator: "Out of order." The stairwell, four floors. Footsteps of a neighbour somewhere below (harmless, actually Mr. Lindqvist).
- 2:00 4th-floor hallway. Mr. Lindqvist's TV through door 4C. Normal.
- 2:30 **Inside 4B. Lock the door. Chain on.** Warm light. The music shifts to a soft, warm ambient piece for the first time in the game. *The deepest release.*
- 3:00 Routines (optional; the player can do them in any order): put keys in the bowl, hang her coat, switch on lamps, text Jess ("Home. Safe. Never doing overtime again."). Jess: "THANK GOD. Feed Biscuit and sleep." **Biscuit doesn't come.** Calling "Biscuit?" gets no answer.
- 4:00 **Checkpoint.**

**Wave 2: Wrong Details (5:00–10:00). Director: Inside (scripted).**
Each change is triggered when the player **isn't looking** at it, after visiting another room (repetition with change):
- 5:00 **The kettle is warm.** She didn't use it this morning.
- 5:40 **Two mugs on the drying rack.** She lives alone.
- 6:20 **The bathroom mirror is fogged**, the shower's wet, and a heart is drawn in the steam.
- 7:00 **The fridge photo of Nora and Jess:** Jess's face is scratched out. (In Chapter 1 it was face down; now it's defaced. Escalation.)
- 7:40 **Hidden camera 1:** the smoke detector over the living room has a tiny red light. In phone camera mode, its lens shows a **red flare.** *Teaches camera finding.* **Clue 9.**
- 8:20 **Her bedroom laptop is open.** "Remote support session active. Ticket #4471." (Clue 1 and Clue 2 pay off.) A folder on the desktop: **NORA**. Inside: hundreds of photos from weeks of commutes, her desk, the store, the train... **Clue 10.** The last photo was taken **tonight, from inside her bedroom closet**, showing the bed she's standing next to.
- 9:15 From the bedroom closet, behind its closed door: **a meow.**
- 9:30 Hand on the closet door handle. Hold to open... *The player chooses when.*
- 10:00 **Checkpoint.**

**Wave 3: The Hunt (10:00–16:00). Director: Hunt (final).**
- 10:00 The closet opens. **Biscuit shoots out** (a cat jump scare: release and spike at once). Behind the hanging clothes, the closet is empty. *A breath out...*
- 10:10 Her phone clock ticks to **11:42 PM**, the time in the prologue's "Seen" receipt. **Every light in the apartment goes out.** In the hallway, the fuse box door swings open. **The front door chain is OFF.** He's not outside. He's been in the apartment the whole time, and now he's between her and the front door.
- 10:30 **The phone flashlight turns off by itself.** A message: "**No need for that. I can see you fine.**" Attached: a live still from **hidden camera 2 (the bedroom alarm clock)**, showing her, right now.
- **Hunt rules:**
  - The apartment is dark except for street light through the windows, the TV's standby glow and lightning flashes.
  - **He hunts with AI pursuit** (§9, Hunt mode): he patrols, listens, and moves to wherever the cameras last saw her.
  - **Hidden cameras (3)** feed him her position. Find them (phone camera, red flare) and **cover or unplug them** (hold interact, 2 seconds). Each one covered removes part of his map.
  - **The phone rings at random** (3 times during the hunt) with a loud ringtone that draws him. Press and hold "Silence" (1 second) to stop it. Faster is safer.
  - The flashlight can be switched back on once camera 1 is covered ("Remote session interrupted"), but its battery has dropped to 15%.
  - **Hiding spots:** under the bed, in the bathtub behind the curtain, the hall closet, behind the sofa. **He checks spots he saw you enter** (§9).
- **Three ways out** (the player discovers them):
  1. **Front door:** undo the chain (already off), then **two locks** (he relocked them, hold 2 seconds each), then out. He'll hear it.
  2. **Balcony:** in the bedroom, open the sliding door (stiff, hold 3 seconds), climb over, drop to the fire escape. Requires being in the bedroom with him away.
  3. **Call 911 and survive:** dial 911 from the phone (phone use is very visible on camera), give the address in a short whispered call, then **survive about 2.5 minutes** until the police arrive (sirens grow louder). Hide and move.
- **The reveal** happens whichever exit the player goes for: at the moment of closest contact (a catch, or the scripted last approach), **his hood falls back in the light of a lightning flash or the phone screen.** It's Evan: ordinary, smiling, almost apologetic. He says one line, calmly: "**I fixed your laptop, Nora. You never even said thank you.**" Then the escape completes.
- 16:00 **Chapter end → Epilogue.**

### 7.5 Epilogue: "Read" (2 min)

Which ending plays depends on the exit used. An extra layer depends on the **evidence score** (§5).

| Ending | What plays |
|---|---|
| **A: "Door"** | Nora bursts into the hallway. Mr. Lindqvist's door opens and he pulls her inside, then locks it. Later, police lights wash over his living room. Officers search 4B: it's empty, and he's gone down the fire escape. On her phone, from Unknown: "**See you soon.**" It turns to **Seen.** |
| **B: "Window"** | Down the fire escape, onto the street. The rain stops. She looks up: in her lit bedroom window, Evan stands and **waves**. Sirens in the distance. |
| **C: "Call"** | Sirens and torches. Officers find him in the hall closet. Final shot: Nora in the back of an ambulance, wrapped in a blanket with Biscuit in her lap. A notification on her phone: "**Remote support session active.**" Then: "Session ended." |
| **Evidence layer** | **5 or more pieces:** a closing card: "*Nora's photos led police to Evan Marsh (in endings A and B, he was arrested two days later at his apartment). He was convicted of stalking and unlawful surveillance. Nora moved to be closer to Jess.*" **Fewer than 5:** "*Without enough evidence, Evan Marsh was released on bail pending trial.*" Then a last phone vibration: Unknown: "**Miss me?**" |
| **Credits** | Followed by a short card: "*If someone is watching you, you're not overreacting.*" and a link to the Support page. |

---

## 8. Phone message script

**Thread: Jess 💛** (real number: +1 555 0134)
- Jess (9:51): Still at work?? It's FRIDAY
- Nora: Q4 report. last one I swear
- Jess: you said that in October
- Jess: don't take the shortcut home. love you
- Nora: ❤️
- *(Chapter 1, kitchenette)* Jess: [cat meme image] this is biscuit when you're late
- Jess (Chapter 2 start): home yet?
- Nora: walking to the train now
- Jess (Chapter 3): call me when you're home ok? love u
- Nora (Chapter 4): Home. Safe. Never doing overtime again.
- Jess: THANK GOD. feed biscuit and sleep 😴

**Thread: Unknown**
- (Prologue) [Photo: the office tower, window circled]
- Nora: who is this? → *Seen 11:42 PM*
- (Chapter 1, wave 2) You look tired. You should go home.
- (Chapter 1, end) Jess is right. Don't take the shortcut.
- (Chapter 2, if the alley was taken) I said don't take the shortcut.
- (Chapter 2, end) Run faster next time.
- (Chapter 3, on the train) You always sit in the last car. *(He knows her habits.)*
- (Chapter 4, hunt) No need for that. I can see you fine. [live photo]
- (Chapter 4, hunt, after a camera is covered) That wasn't very nice.
- (Chapter 4, hunt, after all three are covered) Nora. Come out.
- (Epilogue A) See you soon. → *Seen*
- (Epilogue, low evidence) Miss me?

**Thread: "Jess" (spoofed, +1 555 0143)**
- (Chapter 2) Babe I'm outside your building, where are you??
- (Chapter 2, if the player replies) Just come home. I'll wait.

*Writing rules:* Nora writes in lowercase when she's casual and in proper sentences when she's scared. Jess uses emoji. Unknown never uses emoji or exclamation marks, and he always uses correct punctuation.

---

## 9. The stalker: AI specification

### 9.1 Two layers (from Alien: Isolation)
- **Watcher Director (macro).** Always knows where the player is. It keeps a **menace gauge (0–100)**, chooses his mode, picks sighting spots and decides when he backs off.
- **Stalker agent (micro).** A navigation-mesh character with senses. It acts on what the director tells it and on what it perceives itself.

### 9.2 Menace gauge
- **Rises** with: him being visible to the player (+4 per second), being within 10 m (+3 per second), chase active (+6 per second), player sprinting near him (+2 per second).
- **Falls** with: calm time (−2 per second), being in a safe room (−5 per second).
- **Thresholds:** above 70, the director starts a **back-off**. He leaves, there's a 60–120 second sighting cooldown, and a "calm" message or a Jess text fires. Below 20 for 90 seconds, the director schedules a **sighting**.
- Scripted beats override the gauge, but the gauge still controls the timing of the "filler" sightings between scripted beats.

### 9.3 Modes
| Mode | Behaviour | Used in |
|---|---|---|
| **Absent** | Not present. No sightings. | Prologue, Chapter 1 wave 1, Chapter 4 wave 1 |
| **Glimpse** | Appears at a **sighting point** for 1.5–6 seconds, then disappears the moment line of sight breaks or the player gets within 12 m. Never seen arriving or leaving. | Chapters 1–3 |
| **Shadowing** | Follows on the navmesh 15–30 m behind, keeping out of the player's direct view. **Stops when the player stops**, with footstep audio. Visible in the selfie camera, reflections and corners. | Chapter 2 |
| **Gaze** | Moves only during flickers when not observed (§7.3). | Chapter 3 carriage |
| **Approach** | A scripted slow walk toward the player. Speed 1.1 m/s. | Elevator, set pieces |
| **Chase** | Pursues the player. His speed matches the player's sprint speed plus or minus a little, to hold a **target gap** (Chase 1: 6 m, Chase 2: 4 m) with an invisible "rubber band." Mistakes shrink the gap: running into a dead end, stopping, vaulting badly, a closed route. Losing him: break line of sight for 6 seconds and stay quiet. | Chase 1, Chase 2 |
| **Search** | Goes to the last known position, checks nearby hiding spots (only the ones he saw you near), then patrols for 20–40 seconds. | After a lost chase, Chapter 4 |
| **Hunt** | Patrols the apartment. Moves toward camera sightings, ringtone noises and loud actions. Checks hiding spots the cameras saw you enter. Speed: walk 1.4 m/s, rush 3.8 m/s for 3 seconds when he's sure. | Chapter 4 final |

### 9.4 Sighting points
- Hand-placed markers with tags: `end_of_corridor`, `under_light`, `reflection`, `through_glass`, `across_street`, `cctv`.
- **Valid** only if the point is 15–45 m away, in the player's view cone (but not at the centre), lit (so he's a silhouette against light, or in it), and has an escape path out of sight.
- A sighting point isn't reused within 5 minutes. On a retry, the director picks different points (rule 8).

### 9.5 Senses
- **Hearing:** sprinting, 15 m; walking, 6 m; slow walking or crouching, 2 m; ringtone, the whole apartment; a knocked object, 12 m; the fast "turn around" scuff (Chapter 2), 10 m.
- **Sight:** a 70° cone, 25 m in light and 8 m in the dark (flashlight on counts as light).
- **Hiding:** if he sees the player enter a hiding spot, he checks it after a 3–6 second delay. If not, he passes by and may pause outside it (heartbeat, held breath).

### 9.6 Animation set (from Quaternius UAL 1 and 2)
Idle, slow walk, walk, jog, sprint, turn on the spot, look around, crouch-and-look (checking under the bed), open door, reach and grab. Head look-at controlled in code (so he turns his head to look at the player).

---

## 10. The player: controls and numbers

| Action | Keyboard and mouse | Controller | Value |
|---|---|---|---|
| Move | WASD | Left stick | Walk 1.8 m/s |
| Slow walk (quiet) | Hold Ctrl | Click left stick (toggle) | 1.0 m/s, hearing radius 2 m |
| Sprint | Hold Shift | Hold LT | 4.3 m/s. Stamina 6 seconds, recovers in 8 seconds. Heavy breathing after 4 seconds. **During chases, adrenaline:** stamina lasts 25 seconds and recovers twice as fast, and running out slows you to a jog (3.2 m/s) rather than a stop |
| Crouch | C | B / Circle | 0.9 m/s |
| Interact / hold to do | E (hold) | A / Cross | — |
| Phone up/down | Tab | Y / Triangle | — |
| Flashlight | F | D-pad up | Battery 100% lasts about 9 minutes. Chapter 4: starts at 15% |
| Selfie view | Right-click while phone up | RT | Image delay 0.15 s, grainy |
| Photo (evidence) | Left-click while phone up | RB | — |
| Hold breath | Hold Space while hiding | Hold X / Square | Up to 8 seconds, then a gasp (loud) |
| Look behind (fast) | Q | Click right stick | 0.35 s turn. Makes a scuff sound (Chapter 2) |

**Hurt state** (after a struggle escape): 15 seconds of limping (sprint at 3.6 m/s), blurred edges and a heartbeat.

**Camera feel:** a subtle head bob (can be turned off), breathing sway that grows with exertion, a lean when peeking round corners (Q and E while still, optional), field of view 75° by default (60–100).

---

## 11. Getting caught, checkpoints and retries

Following rule 9 (death weakens scares) and rule 5 (don't terrorize):

1. **First catch in an encounter → struggle.** He grabs her. Alternate two keys for 1.5–2.5 seconds (an option changes this to a single hold, for accessibility), a short, close, frightening moment. She breaks free (a shove, a dropped bag) and runs on, hurt (§10). He's slowed for 2 seconds.
2. **Second catch in the same encounter → caught.** A hard cut to black, the sound of breathing, a 1-second sting. **Restart from the checkpoint in under 5 seconds**, no more than 60 seconds back (every chase and wave has a checkpoint).
3. **On retry, the director changes things:** his starting position shifts by 1–3 metres, a different route closes (where there are two options), and different filler sightings play.
4. **After 3 catches at the same checkpoint**, chase speed is quietly reduced by 8% (silent assist, can be turned off in options).
5. **No game-over screen, no lives.** The fear comes from the encounters, not from losing progress.

---

## 12. Sound design

Half the scaring is done by sound.

### 12.1 Layers (mixed by an intensity value, 0–1)
1. **Room tone:** air-con hum (office), rain and traffic (street), tunnel wind and electrical buzz (subway), fridge hum and the neighbour's TV (home).
2. **Foley:** footsteps by surface (carpet, tile, concrete, wet asphalt, metal stairs, wood), her breathing, clothes rustling, phone vibration and taps.
3. **His sounds:** footsteps (heavier, leather soles) and the swish of a wet coat. **Never heard breathing until Chapter 4**, when he's close in the dark.
4. **Drones:** low synthesized drones (made in code), rising with intensity. Different tonal colour per chapter.
5. **Stingers:** used rarely. **One big stinger per chapter at most.**
6. **Music:** only in safe rooms (radio in the kitchenette, the store jingle, soft ambient piece at home), in chases (pulse and percussion), and on the title and credits.

### 12.2 Rules
- **Silence before peaks:** 2–4 seconds of drop-out before every scripted scare (the elevator doors, the loading bay, the closet).
- **Never repeat a cue the same way:** each sound effect has 3+ variations with random pitch (±5%) and volume.
- **Intensity follows him:** distance, line of sight and chase state feed the intensity value, which crossfades the drone layers (the "fear emitter" idea from Dead Space).
- **Spatial audio:** his footsteps are positioned in 3D, with stronger reverb in the stairwell and station.
- **The stop-and-listen beat:** in Chapter 2, his footsteps stop 0.4 seconds after hers. When the director wants to frighten, the gap goes to 0.8 seconds, and once, at the scripted moment, one extra step plays after she stops.

### 12.3 Cue list (sources)
| Need | Source |
|---|---|
| Footsteps (multiple surfaces) | OpenGameArt "Footsteps on Different Surfaces," "Footsteps," "Fantozzi's Footsteps" (CC0, checked per file at download) |
| Rain loops | OpenGameArt "Amb Rain Loop 1/2," "30 CC0 SFX Loops" |
| Doors and locks | OpenGameArt "100 CC0 Metal and Wood SFX," "Door Lock Sounds," "Creaky Light Wooden Door" |
| Elevator | OpenGameArt "Elevator Ding," "Old Elevator Door" |
| Heartbeat, breathing | OpenGameArt "Heartbeat Sounds," "Breathing Tired" |
| Train, tunnel, city | OpenGameArt "Background Rumble Noise," "City Rail Bridge Ambience," plus synthesized wind |
| Drones, fluorescent hum, phone vibrate, ringtone, light-zone "tick," UI | Generated in code / synthesized |

(Any file that turns out not to be CC0 is swapped for another or synthesized. A credits file lists every sound used.)

---

## 13. Visual design

**Style:** grounded and photographic. Realistic scanned and modelled CC0 props, physically based materials, real lighting. No low-poly or retro look.

**Renderer:** Godot 4 Forward+. Real-time global illumination (SDFGI) or baked lightmaps per level (whichever looks better and runs faster), volumetric fog, screen-space reflections (wet ground, office floors), screen-space ambient occlusion, soft shadows, filmic tonemapping.

**Post-processing:** subtle film grain, vignette, slight chromatic aberration at the screen edges, depth of field only in the phone camera view, and exposure adapting slowly (so stepping from bright into dark is temporarily blinding).

| Location | Palette | Key light | Fog | Mood words |
|---|---|---|---|---|
| Office | Cold white-blue, beige carpet, black windows | Fluorescent panels (zones), monitor glow, red exit signs | None inside; city haze outside | Exposed, sterile, watched |
| Street | Sodium orange vs. cold blue shadow, wet black asphalt | Streetlights (pools of light), shop signs, car headlights | Light, plus rain and steam | Lonely, wet, pursued |
| Store | Overbright white, colourful packaging | Harsh fluorescents | None | Fake safety, artificial |
| Subway | Sickly green-white tile, grey concrete | Flickering tubes, train interior light | Light haze in tunnels | Trapped, mechanical |
| Home (safe) | Warm amber lamps, wood, plants | Lamps, TV, kitchen pendant | None | Cozy, private |
| Home (hunt) | Blue-black, moonlight, lightning white | Street light through blinds, phone screen, lightning | Slight haze | Violated, blind |

**Rain:** GPU particles near the player, streaks on windows, puddle ripples (a shader), and wetness on materials (darker, glossier) outside.

**The stalker's look:** a dark, slightly blue-grey coat that catches rim light, so he reads as a silhouette. No visible face until the reveal. He's lit so his outline is clear against light sources.

---

## 14. Accessibility, options and responsible handling

**Options:**
- Subtitles (on by default) for whispered lines, sound captions ("[footsteps stop]") and phone text size.
- Field of view, head bob on/off, camera shake on/off, motion blur off by default.
- **Photosensitivity mode:** reduces light flicker (subway, Chapter 4 lightning) and the light-zone switching speed.
- **Stinger volume** slider separate from the master volume (turn down jump scares).
- Hold-to-interact can be changed to press.
- The chase assist from §11 can be turned off.
- Full key and button remapping, mouse sensitivity, invert Y.

**Responsible handling of stalking:**
- The specific content note from the top of this document is shown at first launch and on the store page.
- The **Support** page in the main menu lists stalking and domestic-violence helplines (for example the US National Domestic Violence Hotline, 1-800-799-7233, and international equivalents), plus general advice that **finding stalkerware is a reason to talk to an advocate before removing it** (from FTC guidance), so the game doesn't model unsafe advice.
- Nora is never blamed in the writing. No character suggests she brought this on herself.
- Evan isn't glamorized or made sympathetic. His calm "normality" is the horror.
- No sexual content and no on-screen violence against Nora beyond the grab in a struggle.
- The spyware is shown as *effects* (a light, a popup, a folder), never as a how-to.

---

## 15. Asset manifest

All CC0, checked available from this session. Poly Haven IDs are its asset slugs. Download at 2K texture resolution (4K for hero props such as the laptop, desk and front door).

### Models (Poly Haven)
- **Office:** `metal_office_desk`, `classic_laptop`, `modern_arm_chair_01`, `office_notepads`, `stationery_supplies`, `vintage_stapler`, `clipboard`, `mounted_fluorescent_lights`, `wall_clock`, `fire_alarm`, `WetFloorSign_01`, `CoffeeCart_01`, `projector_screen`, `steel_frame_shelves_01/02/03`, `security_camera_01/02`, `cardboard_box_01`, `industrial_pastic_container`
- **Street:** `modular_urban_apartments_facade`, `modular_fire_escape`, `street_lamp_01/02`, `rollershutter_door`, `rollershutter_window_01/02/03`, `modular_chainlink_fence`, `utility_box_01/02`, `fire_hydrant`, `water_manhole_cover`, `concrete_road_barrier/_02`, `metal_trash_can`, `exterior_aircon_unit`, `security_light`, `modular_street_seating`, `modular_electricity_poles`, `modular_metal_gutter`, `covered_car`, `street_rat`, `modular_airduct_rectangular_01`, `hand_truck`, `plastic_crate_03`
- **Store:** `CashRegister_01`, `steel_frame_shelves_*`, `worn_metal_rack`, `cardboard_box_01`
- **Subway:** `mounted_fluorescent_lights`, `modular_street_seating`, `metal_trash_can`, `security_camera_01`, `WetFloorSign_01`
- **Apartment:** `sofa_02`, `sofa_03`, `modern_coffee_table_01`, `vintage_electric_kettle`, `vintage_microwave`, `electric_stove`, `television_02`, `old_bed_frame`, `painted_wooden_nightstand`, `ornate_mirror_01`, `hanging_picture_frame_01/02/03`, `modern_ceiling_lamp_01`, `dining_table`, `dining_chair_02`, `wooden_bookshelf_worn`, `fire_alarm` (hidden camera), `alarm_clock_01` (hidden camera), `power_box_01` (fuse box), `ceiling_fan`, `modern_wooden_cabinet`, `side_table_01`

### Textures (Poly Haven / ambientCG)
- **Office:** `OfficeCeiling001–006` (ambientCG), `CarpetSubstance001` or `Carpet012/016` (ambientCG), `painted_plaster_wall`, `white_plaster_02`, `large_grey_tiles`
- **Street:** `asphalt_02/04/07`, `concrete_pavement`, `concrete_pavers_02`, `brick_wall_08`, `dark_brick_wall`, `painted_metal_shutter`, `concrete_wall_006`
- **Subway:** `long_white_tiles`, `square_tiled_wall`, `dirty_tiles`, `anti_skid_tiles`, `dashed_anti_skid_tiles`, `concrete_floor_worn_001`, `rusty_metal_grid`
- **Apartment:** `laminate_floor_02`, `herringbone_parquet`, `wood_floor`, `plastered_wall_03`, `interior_tiles`, `marble_tiles`, `fabric_pattern_07`, `quatrefoil_jacquard_fabric`
- **Shared:** `metal_plate`, `rusty_metal_02`, `brown_leather`, `fabric_leather_01`

### Sky lighting (Poly Haven HDRIs)
`unfinished_office_night` (office), `cobblestone_street_night` and `modern_buildings_night` (street), `metro_noord` / `metro_vijzelgracht` / `dresden_station_night` (subway, reflections), `small_empty_room_2` (apartment reflections), `rooftop_night` (balcony and window views).

### Characters and animation
- **Quaternius Universal Animation Library 1 and 2** (OpenGameArt, CC0): rigged base model and animations.
- **Grey coat and hood:** modelled as a simple long coat mesh (cloth-like shape) over the base model, with Poly Haven fabric textures. Gloves are part of the hand mesh.
- **Biscuit the cat:** simple low-detail model, almost always seen in shadow or in fast motion (a small rigged quadruped or a shaped mesh with a few hand-made animation poses).

### Built in-engine
Walls, floors, ceilings, cubicle partitions, glass meeting rooms, elevator car and doors, printer, office monitors, vending machine, drinks fridge, store shelving, bus shelter and advert screen, ticket machines, turnstiles, escalators, platform edge, train car interior and connecting doors, apartment doors, closet, bathroom fixtures, balcony railing. All use the textures above, so they match the scanned props.

---

## 16. Build plan, scope control and risks

### Stages
| Stage | Content | Playable result |
|---|---|---|
| **1. Foundations + Chapter 1** | Player controller, phone (texts, flashlight, camera, photos), interaction, light zones, the Watcher Director (Absent / Glimpse / Approach), struggle and checkpoint system, sound system, rendering setup, office level, prologue | Prologue + Chapter 1 (Windows build) |
| **2. Chapter 2** | Shadowing mode, selfie view, rain, street level, store, Chase mode with route closings | + Chapter 2 |
| **3. Chapter 3** | Gaze mode, station and train levels, moving-train effect, Chase 2 | + Chapter 3 |
| **4. Chapter 4 + endings** | Hunt mode, hidden cameras, phone takeover, apartment, three endings, evidence epilogue, menus, settings, saves, content note and Support page | Full game |
| **5. Polish** | Lighting passes, sound mix, scare timing, performance, accessibility checks, credits | Release candidate |

### If time runs short, cut in this order (lowest value first)
1. Lean/peek
2. Hand-made cat animation (use a sound and a fast blur)
3. Alley shortcut in Chapter 2 (keep only the main street)
4. Marlowe Park station (end Chase 2 on a shorter route)
5. Evidence epilogue layer (keep three endings)

**Never cut:** light zones, selfie view, the train carriage, the phone takeover, the struggle system. They're the game.

### Risks
| Risk | Mitigation |
|---|---|
| The stylised base character looks out of place next to realistic props | Coat, hood and gloves cover most of the model; he's lit as a silhouette; face shown only once, briefly, in a lightning flash |
| Realistic lighting runs slowly on modest PCs | Graphics presets (Low/Medium/High), baked lighting where possible, fog and real-time GI only on Medium and up |
| Scares lose impact on retry | Director changes things on retry (§11), struggle escape before restart |
| Players miss clues | Every key clue shown twice; evidence photo prompt when a clue is in view (can be turned off) |
| I can't play the game myself in real time | I'll test each build in headless runs and screenshots, and you play the Windows builds and tell me what feels off |

---

## 17. Sources

**Horror design and pacing**
- [Defining horror as tension (Silent Hill f, GDC)](https://gamedev.net/news/4735-defining-horror-as-tension-silent-hill-f/)
- [The Balancing Act of Tension in Horror Game Design](https://www.gamedeveloper.com/design/the-balancing-act-of-tension-in-horror-game-design)
- [The Back Half Problems of Horror Design](https://www.gamedeveloper.com/design/the-back-half-problems-of-horror-design)
- [Escalating Horror Games: The Pitfall of Survival Horror](https://game-wisdom.com/critical/escalating-horror-games-pitfall-of-the-horror-genre)
- [Eight tools for creating chilling horror (FAITH)](https://gamasutra.com/design/eight-tools-for-creating-chilling-horror-from-the-maker-of-i-faith-i-)
- [The enduring horror of monster encounters in Saturnalia](https://gamasutra.com/design/the-enduring-horror-of-monster-encounters-in-saturnalia)
- [P.T. brings value to short horror](https://www.cgmagonline.com/2021/07/13/p-t-brings-value-to-short-horror/)
- [Silent Halls: P.T. and the uncanny (Press Start)](https://press-start.gla.ac.uk/press-start/article/view/121)
- [The creeping horror of the mundane](https://brignews.com/2025/04/29/the-creeping-horror-of-the-mundane)
- [The Convenience Store (PC Gamer)](https://www.pcgamer.com/this-dollar2-japanese-horror-game-about-a-haunted-convenience-store-really-got-under-my-skin)
- [Almost Home Now (TheGamer)](https://www.thegamer.com/almost-home-now-childhood-fears-dark-indie-horror/)

**Stalker AI, chases and hiding**
- [The Perfect Organism: the AI of Alien: Isolation](https://www.gamedeveloper.com/design/the-perfect-organism-the-ai-of-alien-isolation)
- [How Alien: Isolation's xenomorph finds you](https://www.positioniseverything.net/how-does-alien-isolations-xenomorph-find-you-the-director-senses-and-search-ai/)
- [The art of the chase: Outlast 2](https://gamedeveloper.com/audio/the-art-of-the-chase-level-design-and-player-orientation-in-i-outlast-2-i-)
- [Frictional Games on chase sequences](https://frictionalgames.com/?p=746)
- [Alien: Isolation's stalking xenomorph (Bloody Disgusting)](https://bloody-disgusting.com/editorials/3587886/alien-isolations-stalking-xenomorph-needs-horror-games/)
- [Gaze mechanics: "Hey, Don't Look at Me" (TechTimes)](https://www.techtimes.com/articles/326470/20260903/hey-dont-look-me-reveals-horror-where-direct-stare-kills-not-avoidance.htm)
- [Narramblings #7: No place to hide](https://medium.com/narramblings/narramblings-7-no-place-to-hide-7580e9e56ee5)

**Death and retries**
- [Why horror games need to quit killing us (PC Gamer)](https://www.pcgamer.com/why-horror-games-need-to-quit-killing-us)
- [Don't Fear the Reaper (Dread Central)](https://dreadcentral.com/editorials/486106/dont-fear-the-reaper-how-horror-games-can-get-smarter-about-player-death)

**Film references**
- [It Follows (BFI)](https://www.bfi.org.uk/node/24618)
- [Take One Monster and Pass It On (NPR)](https://www.npr.org/2015/03/12/392299354/take-one-monster-and-pass-it-on)
- [Even the expository scenes of It Follows are deeply unnerving (AV Club)](https://www.avclub.com/even-the-expository-scenes-of-it-follows-are-deeply-unn-1798285924)

**Sound**
- [The sound of silence (PC Gamer)](https://www.pcgamer.com/the-sound-of-silence/)
- [Noises in the dark: the sounds of Dead Space (Game Informer)](https://gameinformer.com/b/features/archive/2009/12/11/feature-noises-in-the-dark-exploring-the-sounds-of-dead-space.aspx)
- [Seeing with your ears: the audio of Alien: Isolation](https://pcgamer.com/the-audio-of-alien-isolation)

**Storytelling**
- [Environmental storytelling (Game Developer)](https://gamedeveloper.com/design/what-you-give-is-what-you-get-environmental-storytelling-in-games)

**Stalking, stalkerware and responsible handling**
- [Stalking apps: what to know (FTC)](https://www.consumer.ftc.gov/articles/stalking-apps-what-know)
- [Helping survivors: what to do when you find stalkerware (Malwarebytes)](https://www.malwarebytes.com/blog/news/2019/07/helping-survivors-of-domestic-abuse-what-to-do-when-you-find-stalkerware)
- [The State of Stalkerware in 2023 (Kaspersky)](https://securelist.com/state-of-stalkerware-2023/112135/)
- [UCL: stalkerware in intimate partner violence](https://www.ucl.ac.uk/computer-science/sites/computer_science/files/mapping_the_state_of_knowledge_on_the_use_of_stalkerware_in_intimate_partner_violence.pdf)
- [You've (Not) Been Warned: content warnings in games (ACM Games)](https://games.acm.org/youve-not-been-warned)
- [Xbox Accessibility Guideline 123](https://docs.microsoft.com/gaming/accessibility/xbox-accessibility-guidelines/123)

**Assets**
- [Poly Haven license (CC0)](https://www.polyhaven.com/license)
- [ambientCG](https://ambientcg.com)
- [Universal Animation Library (OpenGameArt, CC0)](https://opengameart.org/content/universal-animation-library)
- [Universal Animation Library 2 (OpenGameArt, CC0)](https://opengameart.org/content/universal-animation-library-2)
