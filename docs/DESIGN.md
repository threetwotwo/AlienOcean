# Alien Ocean: Design

Version 1.3, 28 Dec 2026. This is the one design doc: lean on purpose. Detail lives in the linked docs, which open in the
phone hub (https://claude.ai/artifact/EvoG2t9NgZib39bWsr47d5, built by project files tools/publish/docs_hub.py).
**Decided** lines carry Gary's date; **proposed** lines are open (section 9). It replaces the Unreal-era design.md 0.9,
a watch-only sim with no player and no goals (archived in Firebase, knowledge/design.md).

## 1. The game

> A child, alone on an alien ocean, finishes the work her crew died for. She charts, films and samples a living world
> and sends it home, with machine companions who are learning what she is.

- **What it is:** an open-world underwater adventure in Godot 4.7.
- **Bar for the look:** a spiritual successor to Abzu, with ten times the detail, keeping Blue Planet II's feel.
- **Decided:**
  - A playable girl with missions (27 Nov).
  - Open world, no level loading (27 Nov).
  - Godot over Unreal (27 Nov, [Decision: Godot](#engine-decision)).
- **What carries over from 0.9:** looking is the main verb, life runs on senses, no combat.

## 2. Pillars, ranked (they break ties)

1. **Looking is the verb.** Notice, approach, understand. The camera is this game's axe.
2. **It feels like real ocean footage**, above and below the surface.
3. **Life is believable.** Real senses, reactions to the girl, no scripted spots.
4. **A child and her guardians:** the girl, Atlas, Tug.
5. **One unbroken journey.** No cuts, no loading screens; the camera leaves her only to go into her eyes.
6. **Calm pressure, no combat.** Depth, dark, weather, time; no antagonists (27 Nov).
7. **60 fps on the M1 Pro** at 1080p ([Fundamentals](#fundamentals)).
8. **Good fish, from day 1** (22 Dec): fish quality is a core pillar, not a later polish.
9. **Cave systems** (22 Dec): a main pillar; caves are where the world turns inward and vertical.
10. **Sound design** (13 Dec): a core pillar; 1.0 includes sound, after the look; audio may be outsourced.

## 3. Setting and story

- **The ocean:** an alien ocean like Earth's. Physics is identical, details are 80 % familiar and 20 % strange, and there are two moons.
- **Pristine:** no human traces except the crew's own.
- **No-touch is relaxed for gameplay** (27 Nov). Sampling does no harm (proposed). Megafauna riding stays.
- **The girl,** about 11, is the sole survivor; a life-support error killed the adults, including her parents. Her name is a placeholder.
- **Atlas** is the ship mind; it prints perfect replica bodies, with no twist. **Tug** is the muscle robot: it lifts, repairs, mines and banters.
- **Haven** is the homebase; subs dock inside it.
- **The mission:** DNA and footage to restore Earth's wildlife. A rocket home is the finale. **Lantern**, Atlas's probe, lays the story trail.
- **Story beats and open gaps:** [Gameplay study](#gameplay-study), [Gameplay module plan](#gameplay-page).

## 4. Core loop

- **Moment (30-90 s):** notice, approach (patience is the skill), observe in first person, sample, Bio-Log entry.
- **Expedition (20-40 min):** chart at Haven, then dive or take the sub, find, return and upload.
- **Campaign:** acts by place and depth, opened by new capability, never keys. The main loop is missions with the companions (27 Nov).
- **What she finds is kept on real things, not on a screen** (28 Dec): Atlas scans a new species with his own light and remembers it; later a wall in the bigger ship shows them all. No book, no counters.
- **The hour is locked** (28 Dec, Gary: "World clock will only go forward when The story continues or when she goes to sleep. So it's locked, not continuous", "she has all the time to observe animal behavior. More control in presentation"). Waves, clouds, stars and animals keep moving; only the hour holds. In code: `hours_per_second` stays 0 wherever she plays, and only the story or her sleep calls `SimClock.set_hours`. Our reading: animal stories loop inside one held hour, a place's first act may wait until she comes near so that she never arrives just after it, and the tide, which follows the hour, holds too.

## 5. World

- **Two levels for 1.0** (5 Dec): the calm lagoon slice and the streamed 4 x 4 km atoll. They share ground, water, light and settings.
- **Open world map** (22 Dec, design now, build later): eleven places, not fewer: Home Water, Long Meadow, Coral Garden, Canyons, Giant Heads, Arch, Sandfall, Boneyard, Kelp, Cathedral, and the Blue Hole with its caves.
- **A natural path** connects them (22 Dec): every place shows or leads to the next. The proposed route goes out along the sand river by daylight and home through the caves (proposed, not yet confirmed by Gary).
- **Caves:** the 13-chamber system under the atoll, with rock locked 12 Nov, stays where it is.
- **Verticality** adds complexity and gameplay (22 Dec): bowls, drops, the Sandfall, cave shafts and the Blue Hole are play spaces, not just views.
- **Composition:** layout authored like a Japanese garden; life and wear grown.
- **Water:** one water model at every depth, with art colours per depth (5 Dec).
- **Detail:** [Streaming handover](#streaming-handover), [Deep water handover](#deep-handover), [Lagoon slice gaps](#slice-gaps).

## 6. Life

- **Creatures** come from the creature maker: traced anatomy, grown coats, real fin rays. They have Finding Nemo appeal on real adult animals. Close-up budget 14,000 triangles.
- **Species:** the hero is the giant trevally (0.7); next come snapper, grouper and damselfish (1.1).
- **Behaviour:** one senses-driven brain for all creatures, reacting to the girl (work started 11 Dec). Schools; physical motion; no jitter.
- **Detail:** [Fish maker design](#fish-design), [Fish maker handover](#maker-handover), [Fish ceiling scores](#ceiling-scores).

## 7. The girl, camera, controls

- **Movement** is ported from Gary's Thalassa prototype and checked against its traces. Swimming follows Abzu; contact follows The Last of Us Part II.
- **Camera:** 3rd person by default, 1st person for interactions, never a cut.
- **Controls:** gamepad first, PlayStation-standard UI, bottom-bar prompts, remappable.
- **Touch:** tactile seabed interaction is the principle (11 Dec).
- **Detail:** [Girl motion handover](#girl-handover), [Thalassa port map](#thalassa).

## 8. Look and technology

- **Target:** key frame v7c. Art direction over realism, but light stays physical; noise is not detail ([Style choices](#style-choices), [Style guide](#style-guide)).
- **Engine:** Godot 4.7 with one GameRoot tick order. Plain-code core with thin engine adapters. Checks run in the cloud, Mac runs on request.
- **Budget:** 16.7 ms on the Performance preset; Quality mean 14 ms or less (6 Dec) ([Performance plan](#perf-plan)).

## 9. Where it stands (11 Dec) and the gaps

| Pillar | Today | Gap |
|---|---|---|
| Looking | Gamepad, prompts, camera | No observe, scan, sample or Bio-Log (planned 1.2) |
| Footage feel | Deep and unified water, god rays, sky | Horizon band, shadow noise, doubled body, meadow reflection |
| Life | Trevally rubric 51, critic 3.75/10 | No fish in the lagoon yet; fish brain just started |
| Guardians | Lore set | No companion in the game |
| Journey | Streaming passes in the cloud | Mac half pending |
| Calm pressure | None | Air, light, depth limits not designed |
| 60 fps | Quality 35.7 ms, Performance 17.5 ms | Over budget |
| Sound | Core pillar (Gary 13 Dec): 1.0 includes sound, after the look; audio may be outsourced | Nothing in Godot yet |

**Open (proposed):**
1. A small observe-and-log loop in 1.0.
2. The fail model for air and light.
3. Why alien DNA helps Earth.
4. Final names.
5. The platform after Mac.

Milestones and pass numbers: [Milestones](#milestones). Today's state: [State](#state). Every other doc: the phone book in the hub.
