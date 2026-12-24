# M1 weigher 0.1.0 (60 fps thread, 24 December 2026)

What a material costs on Gary's M1 Pro, asked in the cloud in about 15 seconds.

It is Mesa's free driver for Apple's GPU (asahi, Mesa 25.2.8), with its stand-in for the kernel part, so it runs without an Apple chip: it compiles
every program as for an M1 Pro (G13S) and draws nothing. `mesa.patch` holds our changes; the built driver lies in
`/mnt/project-files/tools/m1_weight/driver.tgz` and is unpacked by `env.sh`.

    export GODOT=/path/to/Godot_v4.7-stable_linux.x86_64
    tools/m1_weight/weigh.sh coral res://look/seabed_surface.gdshader        # one material
    FULL=1 tools/m1_weight/game.sh /tmp/out keyframe_view                    # every material of the running lagoon (about 4 minutes), and the processor's ms
    tools/m1_weight/game.sh /tmp/out garden_close                            # the processor's ms only (about 1 minute)

A row reads: FS or VS (pixel or corner program), instructions, texture reads, registers, threads, loops, spills (registers written out to memory and read back), size.
Godot builds each pixel program twice, once for every case (with loops) and once for the lights that are there: **the smaller number counts**.

| | pixel program, instructions |
|---|---|
| Godot's own lit grey, nothing else | 5,458 |
| unshaded, the colour worked out at the corners (far_fish) | 534 |
| coral (seabed_surface), after the light net's checking tool went out | 12,421 (48,500 before) |
| rock | 11,770 |
| sand (ground_surface) | 40,475 (117,000 before) |
| near fish (creature_school) | 10,500 with its own parts only (54,772 before the water light table and look/program_fit.gd) |

Since 24 Dec the settings that stand still in play are weighed as the game builds them, as numbers (`look/shader_numbers.gdshaderinc`); `AO_SHADER_NUMBERS=0` weighs them as uniforms.
The haze: 4,280 (9,716 on the morning of 24 Dec). The sea from below: 7,216 with `DEFS="#define SEA_FROM 1"`, the program that swims along, 8,130 with 2 (20,309); from above: 5,027 (10,123). Rock: 7,810 (8,536).
What hangs on the eye alone belongs in vertex(), handed over in flat varyings: the chip keeps only 512 half-words of such values ready by itself, and a heavy program has more.

What to aim for: a thing that fills much of the picture under 12,000; small or many things under 6,000 or unshaded; no spills; fewer than 100 texture reads.
1,024 threads means that the chip can work on many pixels at once, 384 that the program holds too much at the same time (255 registers).

What it can't say: milliseconds of the graphics chip. That is the Mac's to say (`tools/perf_runner/program_bench.gd`), and it is not the instructions alone.
The real driver is Apple's own compiler; its counts differ, the order of things doesn't.
