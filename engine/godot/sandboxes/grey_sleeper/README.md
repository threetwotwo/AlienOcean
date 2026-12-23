# Grey sleeper (sandbox S4, 23 Dec 2026)
The Sleeping Chamber of grey_east_caves, made for a rest. She sits on the mound and does nothing. After about ten seconds small lights wake on the ledges, and an old turtle has been
asleep beside her all along. When its breath runs low it lifts its head, pushes off and swims slowly out and up the skylight to breathe. She may follow, or hold on once it knows her.
Later it comes back to the same bed.

Play: `run_grey_sleeper.command` (Mac) or the scene `grey_sleeper.tscn`. Swim in slowly to the mound, let go of everything. If you swim off, the lights go out and it sleeps on. If you rush in, it leaves.

It never wakes for her sake: its only want is air (`core/m35_lives/sleeper.gd`), which runs out up to three times as fast in front of her (the stage manager's rule), so she need not wait minutes.
The lights are the living lights of the other caves with a threshold. Test: `tests/run_grey_sleeper.sh` (PASS.md), `GAME=1` adds the visits.
Not in yet: the real turtle, sand that lifts as it goes, a night that differs from the day.
