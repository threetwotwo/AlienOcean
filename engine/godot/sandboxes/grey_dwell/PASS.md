# Those that keep to one place: pass numbers (written before the first run, 26 Dec 2026)
Question: can two small finds make her stop on her way through the calm garden? Asked for by the garden's thread, of fish Gary said yes to (`core/m31_school/school_species.json`). Few and calm: five and one.
**The shade.** Under the big plates at the domes hang five red fish with very large eyes. Nothing moves there, and she notices them only when she comes close. She waits, and they turn an eye to her; she comes nearer, and they back off into the dark. If she hangs still they come forward again. If she rushes they are gone to the back.
**The digger.** On the bare sand half way in one fish works alone. It stands on its head, blows the sand away in small clouds, looks with one eye and then the other, picks something up, and goes on to the next place. It keeps an eye on her and its distance. If she rushes it is in its hole, and after a while its face shows.
Prior work: `core/m35_lives/shift.gd` (soldierfish in a cave by day, plain shapes, a night story: not this), `table.gd` (a ray that digs), `graze.gd`, `blockout/blockout_graze.gd` (a mind that moves the game's own fish), `scent.gd` + `blockout_silt.gdshader` (stirred sand). New: `core/m35_lives/shade.gd`, `digger.gd`, `blockout/blockout_dwell.gd`.
Real: the sabre squirrelfish rests by day under table corals and in dens, alone or in small groups, and hunts at night (FishBase; Monaco Nature Encyclopedia). The Picasso triggerfish holds a ground of its own, roots in sand and rubble, keeps away from whoever comes and wedges itself into a hole (Animal Diversity Web; FishBase). Ours: that it blows the sand away with water, as its larger relatives do; all distances and times; that they come forward again to look.

| # | Number | Why |
|---|---|---|
| D1 | shade, nobody there, 6 minutes: every fish where at most 0.2 of the open water is seen, for 0.95 of its time; median speed under 0.05 m/s; each changes its place 1 to 8 times | they rest, but live |
| D2 | two fish nearer than a body for less than 2 % of the time; none out of its room under the roof by more than 0.25 m | no clump, none in the stone |
| D3 | she comes calmly to 2 m and hangs still a minute: four or more look at her, nobody frightened, none nearer than 0.5 m; at 0.8 m they back off | shy, not afraid |
| D4 | she rushes in: all are off inside 0.5 s and at the back; hanging as before within 40 s of her leaving | rushing costs something |
| D5 | digger, nobody there, 6 minutes: 0.5 or more of its time on its head, looking or picking; 12 or more places dug, none twice within 90 s; when it blows or bites the snout is within 16 cm and 7 cm of its place and points 35 degrees or more down | it has work to do |
| D6 | she comes calmly to 3 m and hangs still 90 s: it works on (4 or more places), never nearer than 1.0 m to her, not in its hole | she may watch |
| D7 | she rushes: it is in its hole within 4 s, looks out within 20 s, digs again within 60 s of her leaving | |
| D8 | both, at 30 and 60 steps a second: outside a fright no change of speed over 0.35 m/s in 1/30 s | no jitter |
| D9 | in the calm garden: her visit (G1 to G10) and the crossing (G11) stay green; both together under 0.06 ms a tick over the whole visit, measured alone; no fish's middle in rock | |
| D10 | from her own camera on her way (1920 wide): the shade fish are 60 pixels long or more, free to see, for 1.5 s or more in a slow visit, and none is plain (40 pixels) from farther than 7 m (first written: 6); the digger plainly a fish (16 pixels) for 3 s and 28 pixels or more for 1 s, with four different seeds (first written: 40 for 3 s; it is a hand and a half long and works 2.5 m under her way) | she notices them, but only when she comes close |
