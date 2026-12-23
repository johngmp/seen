# Evan's look: realistic, and a little wrong

Goal (from the user): a real man the player can see clearly, where something feels wrong but they
can't say what.

## What the research says

- **Stillness and silence frighten more than motion.** Michael Myers is defined by stillness and an
  unhurried walk; the actor was told to "walk and not act", and the blank face gives the audience
  nothing to read. (Far Out, RogerEbert.com, Fangoria)
- **Stature and sound carry a pursuer.** Mr. X in Resident Evil 2 is mostly his footsteps and the way
  he fills a corridor; the model is secondary. (PC Gamer interview with the director, GamingBolt)
- **Realistic horror works best with ordinary people.** Fears to Fathom and Chilla's Art scare without
  monsters: everyday settings and plausible people. (Game Rant, GamesRadar)
- **Uncanny = familiar with small errors.** No single feature should look deformed. A face that is
  almost normal, held too still, unsettles more than one that is obviously monstrous.

## What changed

| Before | Now |
| --- | --- |
| A black void inside the hood; read as a robe or a ghost up close | His own pale face under a hood fitted closer to his head |
| Faceless, so nothing to read | A faint, fixed smile, a touch too wide, that never reaches his eyes |
| Normal eyes darkened | Eyes too wide and too pale, with pinpoint pupils, and very wet (they catch every light) |
| Skin darkened | Waxy: pale, greyish, too even, a faint sheen, no warmth under the surface |
| Symmetric face | The left eye a fraction larger and lower than the right |
| Head level | Head always tilted about 7 degrees, whatever he looks at |
| Arms swing as he walks | Arms hang almost still when he walks (they pump normally when he runs) |
| Wide, bent-kneed idle stance | Legs straight and close together: he stands too straight |
| Coat trim glowing pale | Lower-contrast tint: a plain near-black coat with folds |

The reveal still works: the hood drops and it is the same face, now with hair, so the smile the
player glimpsed all night belongs to the man from IT.

Built by `tools/make_characters.py` (EVAN_FACE targets, the fitted hood) and
`tools/make_evan_eye.py` (the eyes); posed in Godot by `scripts/ai/uncanny_pose.gd`.

## Sources

- https://faroutmagazine.co.uk/how-john-carpenter-turned-a-blank-slate-into-an-icon/
- https://www.rogerebert.com/mzs/30-minutes-on-halloween
- https://www.fangoria.com/original/this-isnt-a-man-the-shape-of-halloween/
- https://www.pcgamer.com/resident-evil-2s-director-talks-mr-xs-ai-scary-footsteps-and-the-dmx-mod
- https://gamingbolt.com/seven-years-later-mr-x-is-still-resident-evils-scariest-stalker
- https://gamerant.com/fears-to-fathom-real-life-horror-stories-video-game-adaptation/
- https://www.gamesradar.com/the-scariest-game-ive-played-all-year-is-a-japanese-horror-about-the-dangers-of-stalkers-and-online-fame
