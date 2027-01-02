# M31 fish senses (D11): pass checks, written before the build (R16)

Owner: thread "Make fish notice the girl" (11 Dec 2026). Module: `core/m31_school/fish_senses.gd`, wired into
`school_sim.gd` as D11. Test: `tests/test_fish_senses.gd` (`tests/run_fish_senses.sh`). The school checks S1-S19
(PASS.md) must still pass with senses on (S1 golden runs with senses off: school.py is omniscient).

Principle (old design v0.9 §1.5, DESIGN.md §7): fish know about the girl only through real senses. No fish reacts to her
until it has sensed her; once one has, the existing startle cascade carries the alarm to its schoolmates.

| ID | Check | Measure | Bar |
|---|---|---|---|
| F1 | Vision follows water clarity | still 0.3 m target straight ahead, day: detection range (vision >= 0.5) for c = 0.1, 0.2, 0.5, 1.0 /m | within 5 % of 0.875 x 4.8 / c (the strength's half point) |
| F2 | Blind cone behind | still, quiet girl 3 m straight behind a fish, day, 10 s | awareness stays 0 |
| F3 | Lateral line | girl behind at 1 m/s: strength at 1.5 m; at 5 m; still at 1.5 m | >= 0.5; 0; 0 |
| F4 | Light and her lamp | night (light 0), no lamp, 2 m ahead; moonlight (0.01) range; night + lamp 1 at 20 m | 0; 3.5-4.5 m; >= 0.5 |
| F5 | Hearing | exhale (125 dB) at 10 m: awareness after 3 s (received 105 dB, 10 dB over threshold); still girl (88 dB) at 3 m | 0.45-0.55 (alert, never above 0.55 whatever the level); 0 |
| F6 | Sound onset startle | 80 trevally, a 150 dB splash onset 10 m away | >= 1 fish startled by the sound; no startle without the onset |
| F7 | No twitch (smooth awareness) | 80 fish, girl passes the school 2-30 m away at 0.8 m/s, 40 s: per-step awareness change; reaction direction reversals per fish per minute | change <= 1 - exp(-8 dt) every step; reaction (smoothstep of awareness) reverses <= 4 times per fish-minute (p95, 0.05 dead band) |
| F8 | Tick-rate free | awareness of a step stimulus integrated at 1/30, 1/60, 1/120 s for 3 s | worst difference <= 1e-6 at shared times |
| F9 | School scenarios | 80 trevally, open water, girl 8 m from the school, 10 s: (a) night, still, quiet, no lamp; (b) night + lamp; (c) day, clear (c 0.2), hovering 15 m; (d) day, murky (c 1.0), hovering 15 m | aware share (aw >= 0.5): (a) <= 5 %; (b) >= 80 %; (c) >= 80 %; (d) <= 10 % |
| F10 | Rush in the dark | night, no lamp, girl rushes in from behind at 2.5 m/s (noise model) | fish become aware before contact (lateral line / hearing), >= 1 startled by her, nobody inside her keep-out at the end |
| F12 | The world's light at the school (round 2, 12 Dec) | light_level(sky lux on the sea, depth, Kd) | noon 1; civil twilight (10 lux) 0.64; full moon (0.32 lux) 0.25 +- 0.01; starlight ~0; twilight from 40 m darker than at the surface; never darker as the sky brightens |
| F13 | Her sounds from the game's events (round 2) | girl_noise.gd: 10 s with an exhale at 2 s and a splash at 6 s | 125 dB while the breath runs out, back to her finning level after; 150 dB held >= 0.15 s (seen by a 30 Hz school step); quiet otherwise |
| G11 | In the game (tests/test_game_root.gd, round 2) | every tick, 30/60/120 fps | each school's light = light_level(the sky the last tick left, its depth); the player's view carries her noise 88-150 dB; R2's dawn raises the school's light by >= 0.3 |
| F14 | Rock blocks sight (round 3, 12 Dec) | still, quiet girl 15 m away behind a wall (test ray hook), school tethered on the other side, 10 s, day, clear | aware share <= 5 % walled, >= 80 % open; <= 4 rays per actor per step |
| S28 | Occlusion rays on real Jolt (test_school.gd) | 120 fish, a rock wall between them and a hovering girl, occ_rays 4 vs 0, 2 reps | fish hidden with the wall, none without; main thread added <= 0.05 ms a frame |
| F11 | Cost (cloud CPU) | 120 fish, 1 actor, 300 steps, senses on vs off | added <= 1.0 ms a step (mean) |
| F15 | Keeps an eye on her | a still girl 5 m off, 145, 160 and 175 degrees off its nose, to a fish that knows nothing of her and to one that does | 160: unseen by the first, seen by the second; 175: unseen by both; 145: seen |

Stand-in values (labelled, R15): the noise source levels and the hearing threshold are literature ranges, not recordings
of our girl; HARD_PROBLEMS row "fish senses: real noise levels". Line of sight: 4 rays per actor per step round-robin (a 120-fish school re-tested every second). The light curve (log lux squared) is a stand-in.
