# Alien Ocean: Design

Version 1.0, 11 Dec 2026. This replaces design.md v0.9 (30 Oct, last edited 14 Nov), which described the Unreal era. That copy is
kept in Firebase (project files archive/ue_era/knowledge.tar.gz, `knowledge/design.md`). Every line here is either **decided**
(Gary, with the date) or **proposed** (still open, listed in section 10). Milestones and pass checks: docs/MILESTONES.md. Hard limits: project files FUNDAMENTALS.md.

## 1. What the game is

> A child, alone on an alien ocean, finishes the work her crew died for. She charts, films and samples a living world and sends it
> home, with machine companions who are learning what she is.

An open-world underwater adventure in Godot 4.7, inspired by Blue Planet II, Abzu and Journey. The bar for the look: "a spiritual successor
to Abzu, with detail an order of magnitude higher (macro mode), without losing its Blue Planet II feel."

**What changed from v0.9.** v0.9 described "a living ocean you watch: no combat, no goals", with an invisible documentary camera, in Unreal 5.8.
That is superseded:
- The player is a girl with a body, a camera and missions (Gary 27 Nov 11:28Z).
- There are goals: collect DNA and footage to restore Earth's wildlife (27 Nov 12:43Z).
- The engine is Godot (27 Nov 14:12Z, docs/decisions/2026-11-27-godot-slice.md).
- It is an open world with no level loading (27 Nov 14:12Z).

What carries over is the documentary feeling. Looking is still the main verb. Life still runs on senses, not scripts, and there is still no combat.

## 2. Pillars, ranked (use them to break ties)

1. **Looking is the verb.** Noticing, approaching and understanding life is the core act. The camera and scanner are to this game what the axe is to God of War.
2. **It feels like real ocean footage**, above and below the surface: light, haze, colour loss over depth, everything moving.
3. **Life is believable.** Animals perceive only through real senses, react to the girl, and sometimes surprise. Nothing is a scripted spot.
4. **A child and her guardians.** The emotional engine is the girl, Atlas (the ship mind) and Tug (the muscle robot).
5. **One unbroken journey.** No camera cuts and no loading screens. The camera leaves her only to go into her eyes (3rd person by default, 1st person for interactions).
6. **Calm pressure, no combat.** Tension comes from depth, dark, weather, distance and time. There are no antagonists (Gary 27 Nov 14:11Z, the Journey model).
7. **It runs smoothly on the target Mac** (M1 Pro, 16 GB): 60 fps at 1080p (milestone 0.10).

## 3. Setting

- **An alien ocean very much like Earth's.** Physics is identical, biology is convergent, and the details are about 80 % familiar and 20 % strange. Two moons.
- **Pristine.** There are no human traces apart from the crew's own (Gary 8 Nov). Predators are plentiful, animals grow old and large, and nights are truly dark.
- **The no-touch rule is relaxed for gameplay** (27 Nov 12:43Z). Sampling is proposed to be non-harmful: eDNA, shed scales, recordings. Megafauna riding stays as a respectful bond, taught in a chapter where she is cut off from her AIs.
- **Design principles that still hold** (from 17 Oct):
  - Nothing exists in isolation: every species and asset gets a fit check.
  - Senses drive behaviour.
  - Real maths beats tuned numbers.
  - Everything is grown, not placed.
  - Use a sprinkle of Pixar.

## 4. Cast and story (decided frame; narrative is not the priority now)

- **The girl** is about 11 years old and the only child aboard. She is the sole survivor after a life-support calibration error killed the adults, including her parents (27 Nov 12:59Z). Name: placeholder (Mira proposed).
- **Atlas** is the ship mind. It can print itself into a body, and the prints are perfect replicas, reprinted when destroyed (27 Nov 14:11Z). There is no Atlas twist.
- **Tug** (placeholder name) is the muscle robot and a major character. It lifts in missions, repairs the homebase so rooms open, mines minerals respectfully, and banters.
- **Haven** is the homebase. It is big, mostly stationary, and migrates once or twice. Subs dock inside, and there is a faster small sub for speed chapters.
- **The mission:** a lab and documentary crew came to collect DNA samples and footage to restore Earth's wildlife. Earth needs the footage too, to win support. The finale is a physical rocket carrying the samples and recordings.
- **Lantern** (placeholder) is a charting probe Atlas launches in chapter 1. It lays a non-linear trail that drives the story.
- **Economy:** full game mechanics, but not the narrative focus (27 Nov 14:11Z).

## 5. Core loop

- **Moment (30-90 s):**
  1. Notice: a sound, movement, or a companion pointing.
  2. Approach: animals read speed, light and noise, so patience is the skill.
  3. Observe in first person: scan, film, frame.
  4. Sample without harm.
  5. A companion line, and the Bio-Log entry fills in.
- **Expedition (20-40 min):** pick a target on the chart at Haven, then dive or pilot the sub. Find what the sweep flagged, return and upload.
- **Campaign:** acts go by place and depth: lagoon, reef wall, open blue, night and deep, the place where the crew was lost. New capabilities (depth rating, light, hull, sonar) open the next act; there are no keys.
- **Main loop (Gary 27 Nov 12:59Z):** missions worked together with the AI companions.

## 6. World

- **Two levels for 1.0** (Gary 5 Dec):
  - **The lagoon slice** (calm 2.4 m lagoon, pale glittering sand, seagrass, bommies) is where the look, the girl and the hero fish are proven.
  - **The streamed World Sketch atoll** (at least 4 x 4 km, no loading screens) is where streaming is proven.
  - Both share ground material, water, light and settings.
- **Composition** is authored like a Japanese garden: deliberate and restrained. Life and wear are grown by processes.
- **The sea** is one physical model from both sides: surface, Snell's window, god rays, caustics, colour loss to 400 m. It uses one unified water function with art colours per depth (Gary 5 Dec, dial 0.5).

## 7. Life

- **Creatures:**
  - Built by the creature maker from species records traced from photos: anatomy first, coats grown, fins with real rays.
  - Finding Nemo appeal while reading as real adult animals. Ceiling references: Nestaeric, Monster Hunter Wilds.
  - Close-up budget 14,000 triangles (5 Dec).
- **Hero:** the giant trevally (milestone 0.7). Next come snapper, grouper and damselfish (1.1).
- **Behaviour:**
  - One senses-driven brain for every creature (vision, lateral line, hearing, smell, clocks), with reactions to the girl.
  - Schools run on the Godot school system.
  - All motion is physical (an active ragdoll for heroes, procedural for crowds), with no jitter at any tick rate.
- **Long goal:** a universal creature maker, then new species from text.

## 8. The girl, camera, controls

- **Movement** is ported from Gary's Thalassa prototype (mover, camera, input, rig), checked against its recorded traces. Swimming follows Abzu and free-diver footage. Contact with the ground follows The Last of Us Part II, and should feel "buttery, elegant".
- **The camera** is a no-cut director: 3rd person by default, blending to 1st person for interactions.
- **Controls** are gamepad first, use PlayStation-standard UI with prompts in a bottom bar, and are fully remappable.
- **Touch:** tactile interaction with the seabed is the principle (Gary 11 Dec). Fingers come with the interaction module.

## 9. Look and technology

- **The look:**
  - The key frame v7c is the target.
  - Every look choice Gary made is on the Style choices page.
  - Art direction trumps realism (27 Nov), but light behaves physically.
  - Surfaces read simple and clean: noise is not detail.
- **Engine and tools:**
  - Godot 4.7 with one GameRoot tick order.
  - Plain-code core modules with thin engine adapters.
  - Everything is checked in the cloud, with Mac runs on request.
  - Proven open-source libraries come before our own code (docs/LIBRARIES.md).
- **Budget:** 16.7 ms on the Performance preset; Quality mean 14 ms or less (6 Dec bar). Worst view about 1.5 M triangles, 600 draws.

## 10. Where the design stands (11 Dec) and the gaps

| Area | Today | Gap to the design |
|---|---|---|
| Looking (pillar 1) | Gamepad, prompts and the camera director exist | No observe camera, scan, sample or Bio-Log yet (planned 1.2); the core verb is missing from 1.0 |
| Footage feel (2) | Deep water, unified water, god rays, sky and moons merged | Look gap list: horizon band, shadow noise, doubled body from above, meadow reflection |
| Life (3) | Trevally rubric 51, critic loop 3.75/10; far LODs; school system | No fish in the lagoon yet (0.8); no brain or senses ported for fish; no reaction to the girl |
| Guardians (4) | Lore set | No companion in the game |
| Journey (5) | Atoll is its own level; streaming checks pass in the cloud | Mac half pending |
| Calm pressure (6) | n/a | Depth, dark and time pressure not designed yet |
| Speed (7) | Quality 35.7 ms, Performance 17.5 ms (6 Dec) | Over budget; cuts in progress |
| Sound | Score direction set in the Unreal era (Thomas Newman Finding Nemo feel, Berlin library) | Nothing in Godot |

**Open questions (proposed, not decided):**
1. Bring a minimal observe-and-log loop into 1.0, so the slice shows the main verb.
2. The fail model: what does running out of air or light cost?
3. Why alien DNA helps Earth (proposed: shared genetic code, a late reveal).
4. Final names (girl, Tug, subs, probe).
5. Target platform after Mac.

## 11. Sources

Gameplay study No. 1 (project files plans/gameplay_v2/, 27 Nov); milestone ladder (4 Dec); FUNDAMENTALS.md and the one-page core rules (5 Dec);
design.md v0.9 (archived); Thalassa v20.19 (project files reference/thalassa_v20_19/).
