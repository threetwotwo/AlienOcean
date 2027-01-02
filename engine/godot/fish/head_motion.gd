## Head motion 0.5.0 (faces thread, 23 Dec 2026: moods with a reason, fish/acting.gd; 0.4.0 the jaw muscle works, a bite draws water in; 0.3.0 fish thread, 22 Dec): what a fish does with its mouth, throat and gill covers, for fish drawn without bones (a
## MultiMesh school). The maker's export carries the head's bones, how far each goes and the timed tracks (extras.alien_ocean.swim
## .head_motion, .head_bones: maker head_clip.py); creature_school_mesh.gd puts the bones' weights on the vertices, this file says how
## far each fish has each drive now, and fish/creature_school.gdshader turns the bones.
## Drives, each 0 .. 1 of the species' own reach: jaw (the upper jaw follows by its linkage), throat, cover (gill covers), skull (head lift).
## Every fish breathes: the mouth opens a little, and the covers swing out as it shuts. play(i, "feed") lays a clip over that.
## The eyes look about, and at whatever look(i, ...) gives them; a second set of rows carries each fish's gaze, one pair of numbers an eye.
## A fish with a light organ blinks it (a third set of rows): `hush` 0 .. 1 puts the school's lights out one by one, a startled fish shuts its own.
## The side fins move too (23 Dec, a fourth set of rows; until then a school's side and pelvic fins never stirred): at a cruise they lie along the body and
## flick once a beat, as the maker's clip has them; a slow or hanging fish opens them and rows, left and right in turn; a startled one claps them shut.
## The back fins, the belly's and the tail rise and fold on their own rays (23 Dec, a fifth set of rows): folded half away at a cruise, up in a turn, standing when the fish
## hangs, all flat at a burst. unpaired(i, ...) asks for more or less of each: that is how a mood shows on the whole fish.
## The jaw muscle in the cheek swells as the mouth shuts and is drawn thin while it stands open (its share rides in the lamp's row). A bite sucks: the mouth's
## opening makes water rush in and the covers let it out behind (`water`, `mouth`, `gill`: fish/suction.gd draws what it carries).
## The numbers travel in one small texture, a row a drawn level, read by INSTANCE_ID (a school's four custom numbers are taken).
extends RefCounted

const Acting := preload("res://fish/acting.gd")
const EyeWays := preload("res://fish/eye_ways.gd")

const ROWS := 5                       # the four levels + the shadow copy
const BREATH_JAW := 0.2               # DEFAULT: share of the full gape the mouth opens at each breath of a calm fish (0.13 to 23 Dec: too small to see at arm's length)
const BREATH_THROAT := 0.35           # DEFAULT: ... the throat's floor sinks by this share of its turn, a little after the mouth ...
const BREATH_COVER := 0.45           # DEFAULT: ... and the covers swing out by this share of the full flare (0.3, 0.55, then 0.7 to 25 Dec: past 0.4 the dark behind it opens, a black cut down a clownfish's white band at each breath)
const JAW_REST := 0.06                # DEFAULT: between breaths the lips stand a crack apart in front, as living fish hold them (snapper, trevally, wrasse, 26 Dec); shut tight, every mouth was one drooping fold (blind judge). Each fish its own, REST_OWN more or less
const REST_OWN := 0.4
const CORNER_REST := 0.4              # DEFAULT: a calm fish's mouth corners, up from as built: a living mouth's line runs down to its corner and on a cartoon face that reads as cross; 0.9 is a grin
const BREATH_LAG := 0.35              # DEFAULT (breaths): the covers follow the mouth: water in at the front, then out at the back

const PULL_AT := 3.0                  # DEFAULT (1/s): the jaw muscle swells by 1 - exp(-rate / this) as the mouth shuts at `rate` gapes a second: whole at a bite, a hint at a breath
const PULL_ON := 0.03                 # DEFAULT (s): it hardens this fast ...
const PULL_OFF := 0.22                # DEFAULT (s): ... and lets go this slowly
const PULL_THIN := 0.7                # DEFAULT: stretched over a wide open mouth it stands this much under its rest

const SUCK := Vector2(0.35, 1.55)     # a bite's water, in the clip's own time (1 = the mouth widest): it rushes in between these, fastest at 0.95 of the way to the widest gape
                                      # (Day et al. 2005: peak speed at about 95 % of peak gape) ...
const SPIT := Vector2(1.7, 5.0)       # ... and leaves under the covers between these, while they stand open
const SEE_IT := 0.45                  # DEFAULT (s): a fish sees its bite this long before it takes it (what floats there is drawn from then on)

const CHEW := Vector4(0.26, 3.0, 0.17, 0.3)      # DEFAULT: what is caught is chewed: every x s, y times and each less than the last, the jaw opens by z of its gape and the throat pumps by w of its turn
                                      # (living snappers work a catch back to the throat's own jaws; a mouth that shut and was still again looked like a trap, 25 Dec)
const GAZE_QUICK := 40.0              # DEFAULT (1/s): an eye jumps to what it looks at and then rests on it: a surfperch's jumps last 32 ms (J Exp Biol 218, 1122, 2015; 18 to 28 Dec: a soft slide)
const GAZE_REST := Vector2(0.4, -0.2)      # DEFAULT: where a calm fish's glances centre: a little ahead and down (living snappers and sergeant majors, iNaturalist, 25 Dec: the pupil lies up to a third of the
                                      # eye's radius low). Centred in its iris an eye stares at nothing (blind judges, 25 and 26 Dec)
const LEVEL := Color(GAZE_REST.x, GAZE_REST.y, GAZE_REST.x, GAZE_REST.y)
const GAZE_FAR := 0.8                 # DEFAULT: an eye turned as far as it goes at this sideways share of the direction (sine) ...
const GAZE_RAD := 0.93                # ... which is this angle (rad)
const GLANCE := Vector2(0.8, 0.5)       # DEFAULT: a calm fish's glances go this far from where they centre (toward nose and tail, up and down)
const GLANCE_S := Vector2(0.8, 2.8)   # DEFAULT (s): one every so often (surfperch: one to 2.6 strokes of the side fins, 1.3 to 2 s; 1.2 to 4.5 until Gary's "livelier eyes", 28 Dec) ...
const AGAIN := Vector2(0.22, 0.45)    # DEFAULT (s): ... and now and then a second one right after it: it looks, and looks again
const AGAIN_IS := 0.35                # DEFAULT: so often of all glances
const SKIN_HZ := 4.5                  # DEFAULT, ESTIMATE: the ball and the skin round it are soft: they follow the eye's aim as on a spring of this many swings a second ...
const SKIN_DAMP := 0.45               # DEFAULT: ... go a little past it and settle (1 = never past it)
const STAND_BREATH := 0.12            # DEFAULT, ESTIMATE: ... and stir with each breath, for the mouth's roof lies right under them
# A turning fish holds its view: its eyes turn back in the head as fast as the body turns, then jump on the way it turns, and again (goldfish and butterflyfish alike: Easter et al. 1974; Fritsches and Marshall 2002)
const SLIP_MOST := 0.35               # DEFAULT: they turn back this far (19 degrees) before they jump ...
const SLIP_LEAD := 0.3                # DEFAULT: ... to this far ahead of the turn ...
const SLIP_WAIT := 0.18               # DEFAULT (s): ... no two jumps closer than this ...
const SLIP_HOME := 0.7                # DEFAULT (1/s): ... and drift home once it is over
const ROLL_KEEP := 0.6                # DEFAULT, ESTIMATE: a fish that leans over keeps its eyes level by this share of the lean

const CORNER_GAPE := 0.8  # DEFAULT: a wide open mouth keeps this much less of its corners' mood
const STAND_GAPE := 0.25  # DEFAULT, ESTIMATE: a wide open mouth draws the eye in a little (its floor hangs over the mouth's roof) ...
const STAND_HARD := 0.5   # DEFAULT, ESTIMATE: ... and a hard bite pulls it in further. No fish has lids to shut and none blinks (from 24 to 28 Dec ours did)

const LIT_S := Vector2(0.35, 1.8)     # DEFAULT (s): a flashlight fish turns its organ out for about this long at a time
const DARK_S := Vector2(0.15, 0.5)    # DEFAULT (s): and in between hides it in its pocket. Anomalops at night: about 90 blinks a minute, as long on as off; alone in
                                      # the dark 3 to 37 a minute (PMC6693688). Calmer here, so a school reads as steady stars with a shimmer
const TURN_S := 0.07                  # DEFAULT (s): the organ rolls over this fast

const OAR_HZ := 1.2                   # DEFAULT, ESTIMATE (1/s): how fast a hanging fish of a hand's length rows with its side fins
const OAR_U := Vector2(0.4, 1.4)      # DEFAULT (body lengths a second): slower than the first it only rows, faster than the second the tail does it all
const OAR_REST := 0.9                 # DEFAULT: a rowing fin stands off by this much of the clip's flick (fan_strokes lift_deg) ...
const OAR_PULL := 1.7                 # DEFAULT: ... and swings this much further at each stroke
# A species that rows its way along (wrasses, damselfishes: 'labriform') says so in its export, swim.row_U_BLps: slower than the first it only rows, its body almost
# still, faster than the second the tail does it all. Wrasses use the tail only in the last 0 .. 12 % of the fastest speed they can hold (Walker and Westneat 2002).
const ROW_PULL := 2.9                 # DEFAULT: its side fins swing this much further at each stroke (for OAR_PULL) ...
const OAR_BL := 0.6                   # DEFAULT, ESTIMATE: it gets this many body lengths along on a stroke ...
const OAR_HZ_MAX := 5.0               # DEFAULT (1/s): ... and strokes no faster than this
const OAR_BOTH := Vector2(0.35, 0.9)  # DEFAULT (body lengths a second): hanging, the two fins stroke in turn; under way, both at once
const OAR_LAG := 0.11                 # DEFAULT: a fin is soft: its tip comes this share of a stroke after its root
const SIT_SIDE := 1.5                 # DEFAULT, ESTIMATE: a sitting fish holds its side fins out so far, and keeps them there ...
const SIT_BELLY := 1.5                # DEFAULT, ESTIMATE: ... and its belly fins
const ROW_STILL := 0.18               # DEFAULT: how much of its body's wave is left while it rows
const SETS := 8                       # sets of rows: head, eyes, lamp, side fins, the other fins, the spine, and how strongly each of the mouth's eight shapes is on (two sets)
const FAR_ROW := ROWS * SETS          # the school's two simple far fish: a second block, of which only the lamp's rows, the belly pair's and the other fins' are ever written (their mouth, eyes and side fins rest)
const ALL_ROWS := FAR_ROW + 5 * ROWS + 2
# One mouth, all its parts linked (29 Dec, Gary: "a complete robust and coherent system connecting every relevant body part"; maker mouth_system.py, extras swim.mouth_shapes). What asks (a breath, a bite,
# a mood) asks the jaw; every other part follows the part that pulls it, quicker drawn than let go: the jaw bone, then the lips, still out while the jaw shuts; the throat, then the cheeks, then the gill covers,
# a valve that opens once the cheeks are out. The whole range is baked as eight shapes a point, so the shader adds them up and knows no bones. A pack without them moves as it did.
const LINK_OF := [0, 0, 1, 2, 4]      # what draws maxilla, throat, lips, sides, cover: jaw, jaw, maxilla, throat, sides (indices into PARTS)
const PARTS := ["jaw", "maxilla", "throat", "lips", "sides", "cover"]
const LINK_OWN := 0.5                 # DEFAULT, ESTIMATE: but in a bite, whose own record says it, the jaw draws the throat with it by this share
const LINK_CALM := Vector2(0.5, 0.7)      # DEFAULT, ESTIMATE: what a breath or a mood asks of throat and covers by itself, in shares of these wider reaches (their own tracks were set for 7 degrees of throat, now 21)
const LINK_BREATH := 0.25             # DEFAULT, ESTIMATE: in a calm breath the parts follow within this share of its working time, and come back as quickly as they went: each species keeps its own pace and its rest
const LINK_STEP := 1.0 / 120.0        # s

# Each: spiny back fin, soft back fin, belly fin, tail; 0 = as the maker built it (spread), 1 = folded flat, RAISED = as far up as its muscles take it
const FOLD_CRUISE := Color(0.6, 0.22, 0.3, 0.5)      # DEFAULT, ESTIMATE from photos of schooling snappers: spines mostly down, soft rays laid back a little; the tail 0.85 to 1.05 x as tall as the body is deep on five of them (at 0.12 ours stood 1.25 x, a fan held open for show; even one spread by hand reaches 1.0 to 1.1: 27 Dec)
const FOLD_SPRINT := Color(0.95, 0.6, 0.65, 0.35)    # ESTIMATE: in a sprint it lays them back, they are only drag there (a batfish, whose back and belly fins stand as tall as its body, 28 Dec) ..
const FOLD_AT := Vector2(3.0, 6.0)                   # ESTIMATE (body lengths a second): .. from here to here
const FOLD_HANG := Color(0.12, 0.0, 0.0, 0.4)         # DEFAULT: a slow fish steadies itself with them; its tail stays drawn in (ESTIMATE from the same photos: hanging in their school they hold it no taller than their body)
const FOLD_BURST := Color(1.0, 1.0, 1.0, 0.8)         # DEFAULT: a start is quickest with nothing standing out (perch, trout: Eaton et al.'s C-start films)
const FAN_LEAN := 0.13                # ESTIMATE (rad): how far a fish's tail fan leans to one side at most, one lobe drawn in and the other opened. Read off 14 living tails (27 Dec, maker fins.py LOBES): 5 to 10 degrees off the stalk's way, more in a turn; a soft fan all of it, a stiff sickle its share (shader tail_flex.w)
const FAN_LEAN_S := Vector2(7.3, 2.9)   # DEFAULT (s): ... and that it drifts from one side to the other this slowly, with a quicker part laid over it, so no two fish of a school hold their tails alike and none holds it still
const RAISED := -0.15
const FOLD_S := Vector2(0.28, 0.07)   # DEFAULT (s): how fast fins move when calm and when startled (erector and depressor muscles: a perch lays its back fin down within a tenth of a second)

var mood := Acting.new()              # what each fish feels, and why (show, calm)
var close := PackedByteArray()        # 1 = near enough to her for its feelings to be seen; empty = all
var sharp := PackedByteArray()        # how much of each fish the picture shows: 2 = its face, 1 = its fins and lamps, 0 = nothing; empty = all of it (advance)
var sits := PackedFloat32Array()        # 1 = it sits on its side and belly fins (school_node.gd); empty = nobody does
var eats = null                       # how this species takes its food (fish/eats.gd); null = the bite all share
var suck := SUCK; var spit := SPIT; var chew := CHEW; var chew_cover := 0.0; var idle := true      # ... and what of it is the mouth's
var hush := 0.0                       # 0 = calm: every fish shines and blinks; 1 = all dark
var data := {}                        # the export's head_motion; {} = none: the head stays still
var tex: ImageTexture
var breath_hz := 1.2
var air := {"jaw": BREATH_JAW, "throat": BREATH_THROAT, "cover": BREATH_COVER, "lag": BREATH_LAG, "work": 0.5, "ram": [INF, INF], "ajar": 0.0, "rest": JAW_REST}      # how this species breathes (gaits.json `breath`, breathes())
var _img: Image
var _buf := PackedFloat32Array()
var _n := 0
var _clip := PackedStringArray()      # what each fish is doing ("" = only breathing)
var _t := PackedFloat32Array()
var _far := PackedFloat32Array()      # how much of the clip's reach (a small peck, a full strike)
var _br := PackedFloat32Array()       # breath phase, breaths
var _rate := PackedFloat32Array()     # each fish's own breathing rate
var ways := EyeWays.COMMON            # how this species moves its eyes
var _gaze := PackedColorArray()       # where the eyes stand (toward the nose, up), -1 .. 1: the z-side eye in r g, the other in b a
var _skin := PackedColorArray()       # where the skin round them has come, and how fast it goes
var _skin_v := PackedColorArray()
var _aim := PackedColorArray()        # ... and where they would, if the body stood still
var _spin := PackedVector2Array()     # how it turns, told by whoever moves it: toward its z side (rad a second), and how far that side hangs down (rad)
var _slip := PackedVector3Array()     # how far its turn has carried the eyes back in the head, the seconds to the next jump, the yaw its mood gave it last (deg)
var _held := PackedByteArray()        # 1 = look() holds the aim of the eye that sees it this frame
var _side := PackedFloat32Array()     # which side the target is on (+1 the fish's z side), 0 = ahead, both see it
var _lit := PackedFloat32Array()      # how far each lamp is turned out
var _on := PackedByteArray()
var _turn := PackedFloat32Array()     # seconds to the next turn
var told := PackedByteArray()        # who moves this school may work the lamps itself: 1 = open, for each fish; empty = each blinks by itself
var _shy := PackedFloat32Array()      # at what hush this fish shuts its lamp
var _glance := PackedVector2Array()   # seconds to the next idle glance (each eye's own; eyes that turn together go by the first)
var _next := PackedFloat32Array()     # seconds to its next act of its own accord
var _busy := PackedFloat32Array()     # x how often it does something of its own accord
var _nosy := PackedFloat32Array()     # x how often it looks somewhere else
var _oar := PackedFloat32Array()      # the side fins' own clock, strokes
var _go := PackedFloat32Array()       # how fast each swims (body lengths a second), as last asked
var _curl := PackedVector2Array()     # how far the tips of the two side fins hang behind their roots, strokes
var gait = null                       # how this species drives itself (fish/gait.gd): then its side fins, its fins' wave and how it carries its fins come from there
var row_u := OAR_U
var belly_fold := 0.0      # rad: how far its belly fins turn back (creature_school_mesh.gd belly_fins)
var rower := false                    # the export says this species rows its way along
var _clap := PackedFloat32Array()     # 1 = shut tight against the body
var _secs := 0.0                      # time gone by (s): the slow drift of the tails' fans
var _fold := PackedColorArray()       # where the back, belly and tail fins stand ...
var _fold_v := PackedColorArray()     # ... and how fast they move
var _rest := PackedColorArray()       # what the fish does with them of its own accord
var _ask := PackedColorArray()        # what a mood asks for, and for how long still (s)
var _ask_s := PackedFloat32Array()
var _bold := PackedFloat32Array()
var _owed := PackedVector2Array()     # seconds not yet run: (face, fins and lamps)
var _beat := 0
var _pull := PackedFloat32Array()     # how hard the jaw muscle works, 0 .. 1 = a hard bite
var _gape := PackedFloat32Array()     # the jaw a step ago
var _chew := PackedFloat32Array()     # seconds into the chewing after a catch (INF = none)
var _due := PackedFloat32Array()      # seconds to a bite it has already seen (INF = none)
var _bite := PackedFloat32Array()     # ... and how far it will open for it
var _ways := PackedVector3Array()     # the mouth's middle (x, y, mesh frame) and its height at five gapes; empty = the export does not say
var _slit := Vector3.ZERO             # where the water leaves, under the +z cover (mesh frame)
var _neck := []                       # the head lifts on the neck: two joints, two angles
var linked := {}                      # the export's mouth_shapes; {} = none: jaw, throat and covers go by their own tracks
var farther := false                  # ... and its level 0 carries them too (packed since 2 Jan 2027)
var _tab := [PackedVector4Array(), PackedVector4Array()]      # its table: a row a term, shapes 0 .. 3 and 4 .. 7
var _lag := PackedFloat32Array()      # for the five that follow: drawn, let go (shares of the time the jaw takes to open), and what brings each to its whole
var _kin := PackedFloat32Array()      # each fish's five, two steps each
var _own := Color(0, 0, 0, 0)         # what of wish() a bite's record did not ask for
var _rng := RandomNumberGenerator.new()

func _init(swim: Dictionary, n: int, seed_ := 1, pages := 1) -> void:
	data = swim.get("head_motion", {}); _n = n
	if data.is_empty(): return
	breath_hz = float(swim.get("clips", {}).get("breathe_loop", {}).get("breath_Hz", 1.2)); _rng.seed = seed_ * 9173 + 11
	_clip.resize(n); _t.resize(n); _far.resize(n); _br.resize(n); _rate.resize(n); _next.resize(n)
	_gaze.resize(n); _aim.resize(n); _held.resize(n); _side.resize(n); _glance.resize(n); _lit.resize(n); _on.resize(n); _turn.resize(n); _shy.resize(n); _oar.resize(n); _clap.resize(n); _busy.resize(n); _busy.fill(1.0); _nosy.resize(n); _nosy.fill(1.0)
	ways = swim.get("eye_ways", EyeWays.COMMON); _spin.resize(n); _slip.resize(n); _gaze.fill(LEVEL); _aim.fill(LEVEL); _skin.resize(n); _skin.fill(LEVEL); _skin_v.resize(n); _skin_v.fill(Color(0, 0, 0, 0))
	for i in n: _glance[i] = Vector2(_rng.randf(), _rng.randf()) * 3.0; _on[i] = int(_rng.randf() < 0.8); _lit[i] = _on[i]; _turn[i] = _rng.randf() * 2.0; _shy[i] = _rng.randf_range(0.05, 0.95)
	_fold.resize(n); _fold.fill(Color(0, 0, 0, 0)); _fold_v = _fold.duplicate(); _rest = _fold.duplicate(); _ask = _fold.duplicate(); _ask_s.resize(n); _bold.resize(n); _bold.fill(0.5)
	for i in n: _oar[i] = fposmod(i * 0.618034 + seed_ * 0.37, 1.0)
	_go.resize(n); _curl.resize(n); belly_fold = float(swim.get("belly_fold", 0.0)); var ru = swim.get("row_U_BLps")
	if ru is Array and ru.size() == 2 and float(ru[1]) > float(ru[0]): row_u = Vector2(float(ru[0]), float(ru[1])); rower = true
	for i in n: _br[i] = _rng.randf(); _rate[i] = _rng.randf_range(0.85, 1.15); _next[i] = _rng.randf() * 12.0
	_owed.resize(n)
	_pull.resize(n); _gape.resize(n); _due.resize(n); _due.fill(INF); _bite.resize(n); _chew.resize(n); _chew.fill(INF)
	var w: Dictionary = data.get("water", {}); var bl := float(swim.get("body_length_m", 0.0))
	if not w.is_empty() and bl > 0.0:
		for m in w.mouth_m: _ways.append(Vector3(0.5 - m[0] / bl, m[1] / bl, m[2] / bl))
		_slit = Vector3(0.5 - w.gill_m[0] / bl, w.gill_m[1] / bl, absf(w.gill_m[2]) / bl)
		var nk: Dictionary = data.neck; var up := deg_to_rad(float(data.reach_deg.skull))
		for k in 2: _neck.append([Vector2(0.5 - nk.pivots_m[k][0] / bl, nk.pivots_m[k][1] / bl), up * (float(nk.share[0]) - float(nk.share[1]) if k == 0 else float(nk.share[1]))])
	linked = swim.get("mouth_shapes", {}); farther = linked.get("level0", false)
	if not linked.is_empty():
		for r: Array in linked.table: _tab[0].append(Vector4(r[0], r[1], r[2], r[3])); _tab[1].append(Vector4(r[4], r[5], r[6], r[7]))
		for q in 5: var l: Array = linked.lags[PARTS[q + 1]]; _lag.append_array([l[1], l[2], linked.gains[PARTS[q + 1]]])
		_kin.resize(n * 10)
	_rows = ALL_ROWS * pages; _buf.resize(n * _rows * 4); _img = Image.create_empty(maxi(n, 1), _rows, false, Image.FORMAT_RGBAF); tex = ImageTexture.create_from_image(_img)

## 0 -> 1 with no jump in speed or force at either end (maker head_clip.ease).
static func ease_(t: float) -> float:
	t = clampf(t, 0.0, 1.0); return t * t * t * (10.0 - 15.0 * t + 6.0 * t * t)

## This species' own breath in place of the one all share: hz; jaw, throat, cover = shares of its reach; lag = how far the covers follow the mouth, breaths; work = the share of a breath that is
## movement, the rest is stillness; ram = [from, whole] body lengths a second: so fast it no longer pumps, it swims with its mouth `ajar` and the water runs through (a trevally); rest = how far
## open the mouth stands between breaths (unsaid JAW_REST; a cowfish's small round mouth is hardly ever shut).
func breathes(r: Dictionary) -> void:
	if data.is_empty() or r.is_empty(): return
	breath_hz = float(r.get("hz", breath_hz)); air = air.merged(r, true)

## A fish in a hard shell (fish/gait.gd box): its skull is a part of the shell and does not lift.
func shelled() -> void: _neck.clear()

## This species' own bite in place of the one all share (fish/eats.gd).
func feeds(e) -> void:
	if data.is_empty() or e == null: return
	eats = e; data = data.duplicate(); data.clips = data.clips.duplicate(); data.clips.feed = e.rec.bite
	if e.rec.has("suck"): suck = Vector2(e.rec.suck[0], e.rec.suck[1])
	if e.rec.has("spit"): spit = Vector2(e.rec.spit[0], e.rec.spit[1])
	e.knows(self); var c: Array = e.rec.chew; chew = Vector4(c[0], c[1], c[2], c[3]); chew_cover = float(c[4]); idle = e.rec.has("idle")

func seconds(clip: String) -> float:
	var c: Dictionary = data.clips[clip]; var m := 0.0
	for d in data.drives: for k in c.get(d, []): m = maxf(m, float(k[3]))
	return m * float(c.tempo)

## The four drives of a clip at t seconds.
func drives(clip: String, t: float) -> Color:
	var c: Dictionary = data.clips[clip]; var u := t / float(c.tempo); var out := Color(0, 0, 0, 0)
	for j in 4:
		for k in c.get(data.drives[j], []):
			out[j] = maxf(out[j], float(k[4]) * ease_((u - float(k[0])) / (float(k[1]) - float(k[0]))) * (1.0 - ease_((u - float(k[2])) / (float(k[3]) - float(k[2])))))
	return out

## Fish i does this now (feed, yawn, startle, threat, curious), at `far` of its reach. A clip under way is not cut short (no jump), unless it only startles.
func play(i: int, clip: String, far := 1.0) -> bool:
	if data.is_empty() or not data.clips.has(clip) or _clip[i] != "": return false
	_clip[i] = clip; _t[i] = 0.0; _far[i] = far
	return true

## Fish i has seen something to eat: it opens for it in SEE_IT seconds, `far` of its reach. suction.gd shows what floats there from now on.
func bite(i: int, far := 1.0, in_s := SEE_IT) -> bool:
	if data.is_empty() or _clip[i] != "" or _due[i] < INF: return false
	_due[i] = in_s; _bite[i] = far; return true

## Seconds to the bite fish i has seen; 0 once its mouth is at it; INF = none.
func bite_in(i: int) -> float: return INF if data.is_empty() else (0.0 if _clip[i] == "feed" else _due[i])

## Something happened to fish i (fish/acting.gd REASONS: food, strike, her, rival, fright, rest, effort, ask, clean), `strength` 0 .. 1, over there (`toward`, in its own frame: x ahead, y up,
## z its side): its face, eyes, fins and body answer. false = it is busy with something else, or too far off to be seen.
func show(i: int, reason: String, strength := 1.0, toward := Vector3.ZERO) -> bool: return not data.is_empty() and (close.is_empty() or close[i] == 1) and mood.show(self, i, reason, strength, toward)
## ... and it lets go of it.
func calm(i: int) -> void: mood.calm(i)

## How much of a bite's water has gone in, how much has left again (0 .. 1 each), and how large the bite is.
func water(i: int) -> Vector3:
	if data.is_empty() or _clip[i] != "feed": return Vector3.ZERO
	var u := _t[i] / float(data.clips.feed.tempo); return Vector3(ease_((u - suck.x) / (suck.y - suck.x)), clampf((u - spit.x) / (spit.y - spit.x), 0.0, 1.0), _far[i] * (eats.draws if eats != null else 1.0))

func has_water() -> bool: return _ways.size() == 5

## Where fish i's mouth stands open now, and how high (z), in its own frame (one body length, head toward +x). `d`: its drives (now(i)).
func mouth(d: Color) -> Vector3:
	var q := clampf(d.r, 0.0, 1.0) * 4.0; var k := mini(int(q), 3); var m: Vector3 = _ways[k].lerp(_ways[k + 1], q - k); var p := Vector2(m.x, m.y)
	for j in _neck: p = j[0] + (p - (j[0] as Vector2)).rotated(float(j[1]) * d.a)
	return Vector3(p.x, p.y, m.z)

func gill() -> Vector3: return _slit

## Fish i looks along `to` (a direction in its own frame, before its mood turned it: x ahead, y up, z its side), this frame. The eye on that side sees it; what lies ahead both see. Eyes that turn
## together: the other one turns the other way in the head, both to the same side of the world. A turret of its own looks on as it likes.
func look(i: int, to: Vector3) -> void:
	if data.is_empty() or to.length_squared() < 1e-8: return
	if mood.feels(i) != "": var b := mood.body(i) * (PI / 180.0); to = (Basis(Vector3.UP, -b.x) * Basis(Vector3.BACK, b.y) * Basis(Vector3.RIGHT, b.z)).inverse() * to      # (as the body is turned: school_node.gd, fish_bite.gd)
	var d := to.normalized(); var a := (Vector2(d.x, d.y) / GAZE_FAR).limit_length(1.0); var s := clampf(d.z * 3.0, -1.0, 1.0); var z := s >= 0.0; _held[i] = 1; _side[i] = s
	var o := _at(i, not z); var far := Vector2(2.0 * GAZE_REST.x - a.x, GAZE_REST.y).clampf(-1.0, 1.0).lerp(o, ways.apart).lerp(a, 1.0 - absf(s))
	_aim[i] = Color(a.x, a.y, far.x, far.y) if z else Color(far.x, far.y, a.x, a.y)

func _at(i: int, z: bool) -> Vector2: var c := _aim[i]; return Vector2(c.r, c.g) if z else Vector2(c.b, c.a)

func glance_soon(i: int, s: float) -> void: _glance[i] = Vector2(s, s + 0.4 * ways.apart)

## Whoever moves fish i tells how it is turning now, as drawn: toward its z side (rad a second) and how far that side hangs down (rad). What its mood adds the eyes know by themselves.
func turned(i: int, yaw_rate: float, lean: float) -> void:
	if not data.is_empty(): _spin[i] = Vector2(yaw_rate, lean)

func gaze_step(i: int, dt: float) -> void:
	var feels := mood.feels(i) != ""; var held := _held[i] == 1; var near := 0 if _side[i] >= 0.0 else 1; var two: bool = ways.apart > 0.5; _held[i] = 0
	for e in (2 if two else 1):
		_glance[i][e] -= dt
		if _glance[i][e] > 0.0 or (_oar[i] > 0.5 and not feels) or held and (not two or e == near): continue      # (surfperch look elsewhere as the side fins stroke out)
		var g := GLANCE * float(ways.far); var a := Vector2(_rng.randf_range(-g.x, g.x), _rng.randf_range(-g.y, g.y)); var at := GAZE_REST; var often: float = ways.often
		if feels: a *= mood.ch(i, Acting.ROAM); at = mood.eyes(i); often *= mood.ch(i, Acting.LOOKS)
		_glance[i][e] = _rng.randf_range(AGAIN.x, AGAIN.y) if _rng.randf() < AGAIN_IS else _rng.randf_range(GLANCE_S.x, GLANCE_S.y) / (_nosy[i] * often); var c := _aim[i]; var p := (at + a).clampf(-1.0, 1.0)
		if not two: var q := (at + Vector2(-a.x, a.y)).clampf(-1.0, 1.0); c = Color(p.x, p.y, q.x, q.y)
		elif e == 0: c.r = p.x; c.g = p.y
		else: c.b = p.x; c.a = p.y
		_aim[i] = c
	var w := _spin[i]; var s := _slip[i]
	if feels: var b := mood.body(i); w += Vector2(deg_to_rad(b.x - s.z) / maxf(dt, 1e-4), deg_to_rad(b.z)); s.z = b.x
	else: s.z = 0.0
	s.x = clampf((s.x + w.x * dt / GAZE_RAD) * exp(-SLIP_HOME * dt), -0.6, 0.6); s.y -= dt
	if absf(s.x) > SLIP_MOST and s.y <= 0.0: s.x = -signf(s.x) * SLIP_LEAD; s.y = SLIP_WAIT
	_slip[i] = s; var r := w.y * ROLL_KEEP / GAZE_RAD; var on := Vector2(float(not held or two and near == 1), float(not held or two and near == 0))      # (an eye that holds something knows where it is already)
	var to := _aim[i] + Color(s.x * on.x, r * on.x, -s.x * on.y, -r * on.y); for k in 4: to[k] = clampf(to[k], -1.0, 1.0)
	_gaze[i] = _gaze[i].lerp(to, 1.0 - exp(-GAZE_QUICK * dt))
	var x := _skin[i]; var v := _skin_v[i]; var hz := TAU * SKIN_HZ; var steps := ceili(dt / 0.017); var h := dt / maxi(steps, 1)
	for q in steps: v = (v + (_gaze[i] - x) * (hz * hz * h)) * (1.0 / (1.0 + 2.0 * SKIN_DAMP * hz * h)); x += v * h
	_skin[i] = x; _skin_v[i] = v

## Both eyes' gaze for the texture: the z-side eye in r g, the other in b a.
func skin(i: int) -> Color: return _skin[i] if not data.is_empty() else Color(0, 0, 0, 0)
func gaze(i: int) -> Color: return _gaze[i] if not data.is_empty() else Color(0, 0, 0, 0)

func light_step(i: int, dt: float, startled: bool) -> void:
	if i < told.size(): _on[i] = told[i]; _lit[i] = move_toward(_lit[i], float(told[i]), dt / TURN_S); return
	_turn[i] -= dt
	if startled: _on[i] = 0; _turn[i] = maxf(_turn[i], _rng.randf_range(1.5, 5.0))
	elif hush >= _shy[i]: _on[i] = 0; _turn[i] = maxf(_turn[i], _rng.randf_range(0.2, 1.5))      # (they come back one by one too)
	elif _turn[i] <= 0.0: _on[i] = 1 - _on[i]; _turn[i] = _rng.randf_range(LIT_S.x, LIT_S.y) if _on[i] else _rng.randf_range(DARK_S.x, DARK_S.y)
	_lit[i] = move_toward(_lit[i], float(_on[i]), dt / TURN_S)

func light(i: int) -> float: return _lit[i] if not data.is_empty() else 1.0
## How far the jaw muscle stands out: 1 = a hard bite, below 0 = drawn thin over an open mouth.
func pull(i: int) -> float: return _pull[i] - PULL_THIN * _gape[i] if not data.is_empty() else 0.0
## How far the eye and the skin round it stand out of the head, -1 (drawn in) .. 1.
func stand(i: int) -> float:
	return clampf(mood.ch(i, Acting.STAND) + STAND_BREATH * sin(TAU * _br[i]) - STAND_GAPE * _gape[i] - STAND_HARD * maxf(_pull[i], 0.0), -1.0, 1.0) if not data.is_empty() else 0.0
## ... in the texture (creature_school.gdshader seat_pose): 0 = the eye does not move in its skin (a fish drawn by a level that has no skin to follow it).
static func seat(v: float) -> float: return 2.0 + v

## The mouth's corners, -1 down .. 1 up; an open mouth stretches them flat.
func corner(i: int) -> float:
	if data.is_empty(): return 0.0
	var m := clampf(mood.ch(i, Acting.CORNER), -1.0, 1.0) if mood.feels(i) != "" else 0.0
	return (m + CORNER_REST * maxf(1.0 - 2.0 * absf(m), 0.0)) * (1.0 - CORNER_GAPE * _gape[i])

## (and which fish it is: the drawn order changes with the view. The corners ride on that whole number, never as far as the next one: 0.45 = all the way up)
func put_light(row: int, k: int, v: float, i := 0, hard := 0.0, seat_ := 0.0, corners := 0.0) -> void: put(2 * ROWS + row, k, Color(v, i + 0.45 * corners, hard, seat_))

## Fish i's side fins at its own speed u (body lengths a second; not the speed its body's wave is drawn at, which never falls below steady.U_min), at `beat` of its tail (rad), turning by `bend`: how far the +z one, the other, both
## pelvics stand off and how far each fan opens, in strokes of the maker's clip (0 = laid along the body).
func fins(i: int, u: float, beat: float, bend := 0.0) -> Color:
	if data.is_empty(): return Color(0, 0, 0, 0)
	var l := 0.0; var r := 0.0; _go[i] = u; var slow := rowing(u); var flick := 0.5 - 0.5 * cos(beat)
	if gait != null: var g: Vector4 = gait.side(i, bend); l = g.x; r = g.y; _curl[i] = Vector2(g.z, g.w) * (1.0 - _clap[i])
	else:
		var a := TAU * _oar[i]; var b := a + PI * (1.0 - smoothstep(OAR_BOTH.x, OAR_BOTH.y, u))
		var pull_ := ROW_PULL if rower else OAR_PULL; l = lerpf(flick, OAR_REST + pull_ * (0.5 - 0.5 * cos(a)), slow); r = lerpf(flick, OAR_REST + pull_ * (0.5 - 0.5 * cos(b)), slow)
		_curl[i] = Vector2(sin(a), sin(b)) * (-0.5 * TAU * OAR_LAG * pull_ * slow * (1.0 - _clap[i]))
		var t := clampf(bend, -1.0, 1.0); l += maxf(t, 0.0); r += maxf(-t, 0.0)       # the fin on the inner side of a turn stands out and holds
	if mood.feels(i) != "":      # held out or clapped to the body, and rowing harder or hardly
		var sc := mood.ch(i, Acting.SCULL); var sd := mood.ch(i, Acting.SIDE); var m := 0.5 * (l + r); l = maxf((m + (l - m) * sc) * (1.0 + minf(sd, 0.0)) + 0.9 * maxf(sd, 0.0), 0.0); r = maxf((m + (r - m) * sc) * (1.0 + minf(sd, 0.0)) + 0.9 * maxf(sd, 0.0), 0.0)
	var sit := sits[i] if i < sits.size() else 0.0
	if sit > 0.0: var prop: float = SIT_SIDE if gait == null else gait.props(); l = lerpf(l, prop, sit); r = lerpf(r, prop, sit); _curl[i] *= 1.0 - sit; var h := 1.0 - _clap[i] * (1.0 - sit); return Color(l * h, r * h, lerpf(belly(i, u, bend), SIT_BELLY, sit) * h, lerpf(lerpf(flick, 1.0, slow), 1.0, sit) * h)
	var c := 1.0 - _clap[i]; return Color(l * c, r * c, belly(i, u, bend) * c, lerpf(flick, 1.0, slow) * c)

## Fish i's pair of belly fins (creature_school_mesh.gd belly_fins): 0 = laid back along its belly, as at a cruise, 1 = as they stand when it hangs. In a turn and when it brakes they come out. What follows is
## seen on the nearest fish alone (gait.show; the fin movement thread's three, its ESTIMATES, degrees): they stir while it hangs, give a little at each stroke of the side fins, and brake with them.
const BELLY_TURN := 0.55      # DEFAULT, ESTIMATE: so far out in a hard turn, as keels
func belly(i: int, u: float, bend := 0.0) -> float:
	var out := maxf(1.0 - smoothstep(OAR_U.x, OAR_U.y, u), BELLY_TURN * smoothstep(0.15, 0.6, absf(bend))); if gait == null or belly_fold < 0.05 or i >= gait.show.size() or gait.show[i] <= 0.0: return out
	var far_ := rad_to_deg(belly_fold); var stir: float = minf(5.0, 0.12 * far_) * gait._on[i] * gait._power[i] * sin(TAU * gait._oar[i] - 1.2)      # (a share of how far it can fold: a batfish's folds by 21 degrees only, and 12 of stir threw it half shut at every stroke)
	if gait.drift.z > 0.0: var a: float = TAU * 2.0 * gait.drift.z * gait._t[i] + 1.7 * gait._own[i]; stir += minf(7.0, 0.22 * far_) * (0.6 * sin(a) + 0.4 * sin(2.3 * a + 1.0))
	var deg: float = 16.0 * gait._stop[i] + stir * minf(out, 1.0)      # (folded on the belly it lies still: at a cruise it poked out with every beat)
	return clampf(out + gait.show[i] * deg_to_rad(deg) / belly_fold, 0.0, 1.6)

## wings: how high the two stand when they beat as wings (rad, + = up; fish/gait.gd): it rides with the pelvics' number.
func put_fins(row: int, k: int, c: Color, tips := Vector2.ZERO, wings := 0.0) -> void: put(3 * ROWS + row, k, Color(bent(c.r, tips.x), bent(c.g, tips.y), bent(c.b, wings), c.a))

## A side fin's lift and how far its tip hangs behind, both in one number for the texture (creature_school.gdshader fan_pose takes them apart).
static func bent(lift: float, tip: float) -> float: return lift if tip == 0.0 else clampf(lift, 0.0, 15.9) + 16.0 * roundf(100.0 * clampf(tip, -1.2, 1.2) + 128.0)
func curl(i: int) -> Vector2: return _curl[i] if not data.is_empty() else Vector2.ZERO

## How much a fish at speed u (body lengths a second) lives by its side fins, 1 = it only rows; and what that leaves of its body's wave.
func rowing(u: float) -> float: return 1.0 - smoothstep(row_u.x, row_u.y, u)
func wave_left(u: float) -> float: return lerpf(1.0, ROW_STILL, rowing(u)) if rower else 1.0

## A mood holds fish i's back (spiny, soft), belly and tail fins so for `for_s` seconds; ask again to keep them there. RAISED .. 1 each.
func unpaired(i: int, spiny: float, soft: float, belly: float, tail: float, for_s := 0.5) -> void:
	if data.is_empty(): return
	_ask[i] = Color(clampf(spiny, RAISED, 1.0), clampf(soft, RAISED, 1.0), clampf(belly, RAISED, 1.0), clampf(tail, 0.0, 1.0)); _ask_s[i] = for_s

## Where they stand now, at speed u (body lengths a second), turning by `bend`.
func unpaired_now(i: int, u: float, bend := 0.0) -> Color:
	if data.is_empty(): return Color(0, 0, 0, 0)
	var w := FOLD_HANG.lerp(FOLD_CRUISE, smoothstep(OAR_U.x, OAR_U.y, u)); var turn := smoothstep(0.1, 0.6, absf(bend))      # (in a turn they stand up, a keel)
	if gait != null and u > FOLD_AT.x: w = w.lerp(FOLD_SPRINT, smoothstep(FOLD_AT.x, FOLD_AT.y, u))
	w.r += 0.3 * (0.5 - _bold[i]); w *= 1.0 - turn
	if gait != null and (not gait.plain or i < sits.size() or gait.up[i] > 0.01): w = gait.carried(w, sits[i] if i < sits.size() else 0.0, gait.up[i], i)
	_rest[i] = w; return _fold[i]

func put_unpaired(row: int, k: int, c: Color) -> void: put(4 * ROWS + row, k, c)

## The spine in a turn (a sixth set of rows, 25 Dec; creature_school.gdshader spine_line): the front of the body takes the bend first and the rear follows when it comes to the place where
## the front took it, TRAIL body lengths later: so a turn runs back along the fish. `front`, `rear` in 1 / body length, v in body lengths a second.
const TRAIL := 0.3      # DEFAULT: from the middle of the front bend to the middle of the rear one (shader spine_at)
static func trail(rear: float, front: float, v: float, dt: float) -> float: return rear + (front - rear) * minf(dt * maxf(v, 0.6) / TRAIL, 1.0)
## How the two lobes of fish i's tail differ now (rad, + the fan leans up): a tail is hardly ever held as its own mirror image (Gary, 27 Dec).
func fan_lean(i: int) -> float:
	if data.is_empty(): return 0.0
	return FAN_LEAN * (0.65 * sin(TAU * (_secs * _rate[i] / FAN_LEAN_S.x + fposmod(i * 0.618, 1.0))) + 0.35 * sin(TAU * (_secs * _rate[i] / FAN_LEAN_S.y + fposmod(i * 0.382 + 0.2, 1.0))))

## How hard the tail works: thrust = what the water takes at this speed and what the fish gains (DRAG, 1 / body length: ESTIMATE, a gliding fish is down to half its speed after a length and a
## half), and thrust goes with the square of the swing. 1 = it holds its speed; it drives when it starts and lets the tail trail when it slows.
const DRAG := 0.45
static func push(v: float, gain: float) -> float: var hold := DRAG * maxf(v * v, 0.25); return clampf(sqrt(maxf(hold + gain, 0.0) / hold), 0.3, 1.5)
## ... how far the rear's bend is off the front's (the front's rides with the fish's own four numbers); fan: how its tail leans, fan_lean.
## rays: the wave on the soft back fin and the belly's, how far a ray leans and where the wave stands (rad; fish/gait.gd).
func put_spine(row: int, k: int, off: float, fan := 0.0, rays := Vector2.ZERO) -> void: put(5 * ROWS + row, k, Color(off, fan, rays.x, rays.y))

## The fins move on a damped spring: they start and stop softly, and nothing makes them jump.
func fold_step(i: int, dt: float, startled: bool) -> void:
	_ask_s[i] = maxf(_ask_s[i] - dt, 0.0); var to := FOLD_BURST if startled else (_ask[i] if _ask_s[i] > 0.0 else _rest[i]); var k := 2.0 / (FOLD_S.y if startled else FOLD_S.x)
	var x := k * dt; var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x); var d := _fold[i] - to; var q := (_fold_v[i] + d * k) * dt      # (critically damped, exact at any frame rate)
	_fold_v[i] = (_fold_v[i] - q * k) * e; _fold[i] = to + (d + q) * e

## Fish i's temperament (core/m36_individual: bold, lively, curious, 0 .. 1): the lively breathe, row and act more often, the curious look about more, the bold put their
## lights out last.
func temper(i: int, t: Dictionary) -> void:
	if data.is_empty(): return
	_rate[i] = lerpf(0.82, 1.18, t.lively); _busy[i] = lerpf(0.6, 1.6, t.lively); _nosy[i] = lerpf(0.5, 1.8, t.curious); _shy[i] = clampf(t.bold, 0.05, 0.95); _bold[i] = t.bold

func doing(i: int) -> String: return _clip[i] if not data.is_empty() else ""

## Time runs for every fish, drawn or not, but what the picture does not show of one is worked out only every fourth frame, for all four at once (24 Dec 2026:
## 3.7 ms a frame for 420 fish, of which a handful were near enough to have a face). alarm: per fish, > 0 while it is startled (it holds its breath and gapes).
func advance(dt: float, alarm := PackedFloat64Array()) -> void:
	if data.is_empty(): return
	_secs += dt; mood.step(self, dt)
	for i in mood.feeling(): var f := mood.fins(i); unpaired(i, f.r, f.g, f.b, f.a, 0.2)      # (the back, belly and tail fins say it as loud as the face; a real start still folds them)
	_beat += 1; var step := dt; var told := alarm.size() == _n; var all := sharp.size() != _n
	for i in _n:
		var fear := told and alarm[i] > 0.5
		if not all:
			var see := sharp[i]; var o := _owed[i] + Vector2(step, step); var turn := (i + _beat) & 3 == 0
			if see > 0 or turn: light_step(i, o.y, fear); fold_step(i, o.y, fear); o.y = 0.0
			if see < 2 and not turn: _owed[i] = o; continue
			_owed[i] = Vector2(0.0, o.y); dt = o.x
		else: light_step(i, dt, fear); fold_step(i, dt, fear)
		gaze_step(i, dt)
		_oar[i] = fposmod(_oar[i] + dt * _rate[i] * (clampf(_go[i] / OAR_BL, OAR_HZ, OAR_HZ_MAX) if rower else OAR_HZ), 1.0)
		_clap[i] += ((1.0 if fear else 0.0) - _clap[i]) * (1.0 - exp(-(14.0 if fear else 2.0) * dt))
		_br[i] = fposmod(_br[i] + dt * breath_hz * _rate[i] * (mood.ch(i, Acting.BREATH) if mood.feels(i) != "" else 1.0), 1.0)
		if not linked.is_empty(): _link(i, dt)
		var j := wish(i).r; var shut := maxf((_gape[i] - j) / maxf(dt, 1e-4), 0.0); _gape[i] = j      # the muscle: hard while the jaw comes up, thin while it hangs
		var want := 1.0 - exp(-shut / PULL_AT); _pull[i] += (want - _pull[i]) * (1.0 - exp(-dt / (PULL_ON if want > _pull[i] else PULL_OFF)))
		if _due[i] < INF:
			_due[i] -= dt
			if _due[i] <= 0.0: _due[i] = INF; play(i, "feed", _bite[i])
		if _chew[i] < INF: _chew[i] = _chew[i] + dt * _rate[i] if _chew[i] < chew.x * chew.y and not fear else INF
		if _clip[i] != "":
			_t[i] += dt
			if _t[i] >= seconds(_clip[i]):
				if _clip[i] == "feed": _chew[i] = 0.0
				_clip[i] = ""
			continue
		if fear:
			if mood.feels(i) == "wary" or not show(i, "fright"): play(i, "startle")
			_next[i] = maxf(_next[i], 6.0); continue
		_next[i] -= dt
		if _next[i] <= 0.0 and mood.feels(i) == "":       # of its own accord a calm fish does two things: it snaps at the specks before its mouth, and now and then it yawns. (Looks of interest came
			var r := _rng.randf(); _next[i] = _rng.randf_range(6.0, 22.0) / _busy[i]      # at random too, at nothing, to 23 Dec: they need a reason now, show())
			if r < 0.88 and idle: bite(i, _rng.randf_range(0.4, 0.75))
			elif r >= 0.88: play(i, "yawn", _rng.randf_range(0.8, 1.0))

## Nothing of its own accord (a filmed fish, a cutscene): it breathes, and does what play() says.
func hold_acts() -> void: _next.fill(INF)

static func _puff(at: float, w: float) -> float: var s := sin(PI * minf(2.0 * w * fposmod(at, 1.0), 1.0)); return s * s
## Where fish i's drives stand, as its linked mouth has come to them.
func now(i: int) -> Color:
	var c := wish(i); return c if linked.is_empty() else Color(c.r, share(i, 2), share(i, 5), c.a)

## How far part q (PARTS) of fish i's mouth has come, 0 .. 1.
func share(i: int, q: int) -> float: return clampf(wish(i).r, 0.0, 1.0) if q == 0 else clampf(_kin[10 * i + 2 * q - 1], 0.0, 1.05)

func _link(i: int, dt: float) -> void:
	var c := wish(i); var o := _own; var b := 10 * i; var bite := _clip[i] == "feed"; var hold := 1.0; var gt := LINK_OWN; var gc := 0.0
	var T: float = float(data.clips[_clip[i]].tempo) if _clip[i] != "" else LINK_BREATH * air.work / maxf(breath_hz * _rate[i], 0.2)
	if bite: var f: Dictionary = data.clips.feed; var jp := _top(f, "jaw"); hold = maxf(jp * _far[i], 0.05); gt = _top(f, "throat") / jp; gc = _top(f, "cover") / jp
	var steps := ceili(dt / LINK_STEP); var h := dt / maxi(steps, 1)
	for s in steps:
		for q in 5:
			var u: float = c.r if LINK_OF[q] == 0 else _kin[b + 2 * LINK_OF[q] - 1]; var g := _lag[3 * q + 2]
			if q == 1: u = maxf(u * gt * g, o.g * LINK_CALM.x); g = 1.0
			elif q == 4: var w := hold * maxf(gt, 0.05); u = maxf(maxf(u / w - float(linked.valve), 0.0) / (1.0 - float(linked.valve)) * hold * gc * g, maxf(o.b * LINK_CALM.y, mood.asks_cover(i))); g = 1.0      # (covers it holds open on purpose, for a cleaner, open as far as it says: as a breath they came to .55 where .8 was asked, 2 Jan)
			var up := _lag[3 * q] * T; var down := _lag[3 * q + 1] * T if _clip[i] != "" else up; if g != 1.0: u *= g
			var k := b + 2 * q; _kin[k] += (u - _kin[k]) * (1.0 - exp(-h / (up if u > _kin[k] else down))); _kin[k + 1] += (_kin[k] - _kin[k + 1]) * (1.0 - exp(-h / (up if _kin[k] > _kin[k + 1] else down)))

static func _top(clip: Dictionary, drive: String) -> float:
	var m := 0.0
	for k in clip.get(drive, []): m = maxf(m, float(k[4]))
	return m

## The mouth's eight shapes for the shares of its six parts.
func shaped(x: PackedFloat32Array) -> Array:
	var a := Vector4.ZERO; var b := Vector4.ZERO; var r := 6
	for i in 6: a += _tab[0][i] * x[i]; b += _tab[1][i] * x[i]
	for i in 6:
		for j in range(i, 6): var w := x[i] * x[j]; a += _tab[0][r] * w; b += _tab[1][r] * w; r += 1
	return [a, b]

func put_mouth(row: int, k: int, x: PackedFloat32Array) -> void:
	if linked.is_empty(): return
	var c := shaped(x); put(6 * ROWS + row, k, Color(c[0].x, c[0].y, c[0].z, c[0].w)); put(7 * ROWS + row, k, Color(c[1].x, c[1].y, c[1].z, c[1].w))

## Fish i's head: its drives, and close by its linked mouth.
func put_head(row: int, k: int, i: int, close_ := true) -> void:
	put(row, k, now(i))
	if not close_ or linked.is_empty(): return
	var x := PackedFloat32Array()
	for q in 6: x.append(share(i, q))
	put_mouth(row, k, x)

## A mouth held at these drives (a still picture): every part has come to where the jaw, the throat and the covers would bring it.
static func at_rest(d: Color) -> PackedFloat32Array: return PackedFloat32Array([d.r, d.r, d.g, d.r, maxf(0.9 * d.g, 0.5 * d.b), d.b])

## What asks of fish i's drives now: its breath, and the clip over it.
func wish(i: int) -> Color:
	var w: float = 0.5 / air.work; var a := _puff(_br[i], w); var b := _puff(_br[i] - air.lag, w); var m := _puff(_br[i] - 0.5 * air.lag, w)      # one opening, then a rest: mouth, throat, covers after each other
	var c := Color(air.jaw * a, air.throat * m, air.cover * b, 0.0) * (clampf(pow(mood.ch(i, Acting.BREATH), -0.6), 0.7, 1.3) if mood.feels(i) != "" else 1.0)      # (slow breaths are deep, quick ones shallow)
	_own = Color(0, 0, 0, 0)
	if air.ram[0] < INF: var run := smoothstep(air.ram[0], air.ram[1], _go[i]); c = c.lerp(Color(air.ajar, 0.25 * air.throat, 0.5 * air.cover, 0.0), run)
	c.r = maxf(c.r, air.rest * (1.0 + REST_OWN * (2.0 * fposmod(i * 0.618, 1.0) - 1.0)))
	if _clip[i] != "":
		var d := drives(_clip[i], _t[i])
		for j in 4: _own[j] = c[j] * (1.0 - ease_(d[j] * 3.0)); c[j] = _own[j] + d[j] * _far[i]       # the act takes the breath's place
		if _clip[i] == "feed": _own = mood.face(i, _own); return mood.face(i, c)
	elif _chew[i] < INF:
		var k := _chew[i] / chew.x; var less := maxf(1.0 - 0.7 * k / chew.y, 0.0) * _far[i]; var on := sin(PI * fposmod(k, 1.0)); var runs := smoothstep(0.0, 0.4, k) * smoothstep(chew.y, chew.y - 0.4, k); var after := sin(PI * fposmod(k - 0.4, 1.0)) * float(k > 0.4) * runs
		c.r = maxf(c.r * (1.0 - 0.7 * runs), chew.z * less * on * on); c.g = maxf(c.g, chew.w * less * after * after); c.b = maxf(c.b, chew_cover * less * after * after)
	_own = mood.face(i, c); return _own

## Where the eyes look and where the skin round them has come (unsaid: the same), each pair in one number (creature_school.gdshader gaze_of, gaze_skin).
func put_gaze(row: int, k: int, c: Color, s := Color(INF, 0, 0, 0)) -> void:
	if s.r == INF: s = c
	put(ROWS + row, k, Color(_two(c.r, s.r), _two(c.g, s.g), _two(c.b, s.b), _two(c.a, s.a)))
static func _two(a: float, b: float) -> float: return floorf((clampf(a, -1.9, 1.9) + 2.0) * 1000.0) + 0.5 + 0.24 * clampf(b, -2.0, 2.0)

## A school may wear several bodies (school_node.gd Body): each has all these rows once more. The next words go to body p's.
func page(p: int) -> void: _page = p * ALL_ROWS * _n * 4
var _page := 0; var _rows := ALL_ROWS
func put(row: int, k: int, c: Color) -> void:
	var a := _page + 4 * (row * _n + k); _buf[a] = c.r; _buf[a + 1] = c.g; _buf[a + 2] = c.b; _buf[a + 3] = c.a

## A fish too small on screen for a face: its lamp (and which fish it is), its pair of belly fins and its back, belly and tail fins.
func put_small(row: int, k: int, i: int, u: float, bend: float) -> void:
	if data.is_empty(): return
	put(2 * ROWS + row, k, Color(_lit[i], i, 0.0, 0.0)); put(3 * ROWS + row, k, Color(0.0, 0.0, belly(i, u, bend) * (1.0 - _clap[i]), 0.0)); put(4 * ROWS + row, k, unpaired_now(i, u, bend))

## The shadow's row `ns` of a fish with a face: what was just written for the eye at (row, k), with its lamp full on and its eye as built and without corners. (Not worked out a second time.)
func put_shadow(row: int, k: int, ns: int, i: int, hard: float) -> void:
	for set_: int in [0, 3, 4, 5]:
		var f := _page + 4 * ((set_ * ROWS + row) * _n + k); var t := _page + 4 * ((set_ * ROWS + 4) * _n + ns)
		_buf[t] = _buf[f]; _buf[t + 1] = _buf[f + 1]; _buf[t + 2] = _buf[f + 2]; _buf[t + 3] = _buf[f + 3]
	put_light(4, ns, 1.0, i, hard)

## The frame's numbers to the graphics card.
func flush() -> void:
	if data.is_empty(): return
	_img.set_data(_n, _rows, false, Image.FORMAT_RGBAF, _buf.to_byte_array()); tex.update(_img)
