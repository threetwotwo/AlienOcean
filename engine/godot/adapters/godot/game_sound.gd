## The game's sound 1.3.0 (29 Dec 2026, sound thread). A GameRoot plug, in since Gary's card of 29 Dec ("Yes, put it in"); the ship's start-up since the card of 29 Dec, 08:37Z. AO_SOUND_NEW=1: also what waits for a yes (recipes.json, "not_yet"); AO_SOUND_NEW=touch or cave: only the lot that waits for that one yes. AO_SOUND=0: silent; a run without a window is silent too, unless AO_SOUND=1. Three parts that know nothing of each other's trade:
##   SoundEar  (sound_ear.gd)                 the game as numbers and happenings
##   SoundMind (core/m41_sound/sound_mind.gd) which pieces of which recordings, when, how loud (recipes.json)
##   here                                     the voices and the mixing desk
## The desk: "sea" (all that is heard through water), "her" (the water she moves), "atlas" (his rotors and his voice, with a little room), "helmet" (her breath, inside the glass), "air" (over the surface), "ship" (its machines, through the water or through its hull), "cabin" (what is in the glass ball with her) run into "mix", where a slow
## hand evens the loud and the soft and a limiter holds the peaks. As loud as the film he said yes to (-22 LUFS, -18 with music: right for a laptop and a telephone); AO_SOUND_LEVEL=home: 6 dB softer, as games are for a television.
class_name GameSound
extends Node

const VOICES := 48; const DIR := "res://assets/sound/"; const RECIPES := "res://core/m41_sound/recipes.json"; const LEAN := 1.5; const HALF := 2.6; const UNSEEN := 4.0; const PASSING := 42.0      # m: the lens is so far behind her, that is where a sound has its own level. LEAN: left and right are taken from a place so far before the lens, nearer to her: from the lens itself all she does would come from the middle. UNSEEN (dB): what happens out of the picture steps back by so much. PASSING (m/s): how strongly a motor's pitch bends as it flies by: a true sea (1500) would hardly let it be heard, this is told, not measured
static var ON: bool = wanted(OS.get_environment("AO_SOUND"), DisplayServer.get_name() == "headless")
static func wanted(said: String, windowless: bool) -> bool: return said == "1" or (said != "0" and not windowless)
var mind: SoundMind; var ear := SoundEar.new(); var bank := {}; var ready_ := false; var us := 0.0
var _packs := {}; var _cut := {}; var _files := {}; var _voices: Array = []; var _beds := {}; var _went := {}; var _bus := {}; var _eye := Transform3D()
var track: Array = []; var tracking := OS.get_environment("AO_SOUND_TRACK")      # a file: keeps what the ear heard, for tools/sound/play_track.gd (then nothing is played: a film is drawn slower than it sounds)
var stats := {"most": 0, "stolen": 0, "played": 0}

static func there() -> bool: return FileAccess.file_exists(DIR + "grains.json")
func _init() -> void: name = "GameSound"
func _ready() -> void:
	if not there(): push_warning("GameSound: assets/sound is not there (tools/fetch_assets.py), the game stays silent"); return
	bank = JSON.parse_string(FileAccess.get_file_as_string(DIR + "grains.json")); var book: Dictionary = SoundMind.agreed(JSON.parse_string(FileAccess.get_file_as_string(RECIPES)), SoundEar.NEW, OS.get_environment("AO_SOUND_NEW"))
	var gone := SoundMind.known(book, bank); if not gone.is_empty(): push_warning("GameSound: no recordings for %s, these stay silent: run tools/fetch_assets.py" % [gone])
	mind = SoundMind.new(book, bank, int(OS.get_environment("AO_SOUND_SEED")) if OS.get_environment("AO_SOUND_SEED") != "" else 29); _desk(book.buses)
	for f: String in SoundMind.packs(book): _packs[f] = AudioStreamWAV.load_from_file(DIR + f + ".wav").data
	for q: String in book.beds: for r: Dictionary in bank.beds[book.beds[q].of]: if not _files.has(r.file): _files[r.file] = AudioStreamOggVorbis.load_from_file(DIR + String(r.file))
	for i in VOICES: _voices.append({"p": _player("sea"), "till": -INF, "db": -99.0, "rides": "", "off": Vector3.ZERO})
	for b: String in mind.beds:
		var L := []; for l in mind.beds[b].lanes: L.append({"a": _player(book.beds[b].bus), "b": _player(book.beds[b].bus), "fade": 1.0, "len": 1.0})
		_beds[b] = L; _went[b] = [-1.0, 0.0]
	ready_ = true
func _exit_tree() -> void:
	if tracking != "": var f := FileAccess.open(tracking, FileAccess.WRITE); f.store_var(track); f.close(); print("SOUND TRACK ", tracking, " ", track.size(), " ticks")
	for id: String in _bus.keys() + ["mix"]: var i := AudioServer.get_bus_index("ao " + id); if i > 0: AudioServer.remove_bus(i)
func _player(bus: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED; p.attenuation_filter_cutoff_hz = 20500; p.attenuation_filter_db = 0.0; p.max_db = 6.0; p.area_mask = 0; p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED; p.panning_strength = 1.8
	p.bus = "ao " + bus; p.top_level = true; add_child(p); return p

# ------------------------------------------------------------------ the desk
func _desk(B: Dictionary) -> void:
	_new_bus("ao mix", "Master"); var m := AudioServer.get_bus_index("ao mix")
	var hold := AudioEffectCompressor.new(); hold.threshold = -12.0; hold.ratio = 2.0; hold.attack_us = 15000.0; hold.release_ms = 320.0; hold.gain = 0.0; AudioServer.add_bus_effect(m, hold)
	var up := AudioEffectAmplify.new(); up.volume_db = 10.8 + float(OS.get_environment("AO_SOUND_GAIN")) - (6.0 if OS.get_environment("AO_SOUND_LEVEL") == "home" else 0.0); AudioServer.add_bus_effect(m, up)
	var top := AudioEffectHardLimiter.new(); top.ceiling_db = -2.0; top.pre_gain_db = 0.0; top.release = 0.15; AudioServer.add_bus_effect(m, top)
	for id: String in B:
		_new_bus("ao " + id, "ao mix"); var i := AudioServer.get_bus_index("ao " + id); var lp := AudioEffectLowPassFilter.new(); lp.resonance = 0.35; lp.db = AudioEffectFilter.FILTER_12DB; AudioServer.add_bus_effect(i, lp); var r := {"lp": lp, "rec": B[id], "hz": 20000.0, "db": 0.0}
		if B[id].has("room"): var v := AudioEffectReverb.new(); v.dry = 1.0; v.wet = 0.0; v.damping = 0.75; v.spread = 1.0; v.room_size = {"helmet": 0.08, "cabin": 0.2}.get(id, 0.45); v.predelay_msec = {"helmet": 4.0, "cabin": 7.0}.get(id, 38.0); v.hipass = 0.12; AudioServer.add_bus_effect(i, v); r.room = v
		_bus[id] = r
func _new_bus(id: String, to: String) -> void: AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, id); AudioServer.set_bus_send(i, to)
func _turn_knobs(dt: float) -> void:
	for id: String in _bus:
		var b: Dictionary = _bus[id]; var r: Dictionary = b.rec; var k := 1.0 - exp(-dt / 0.09)      # (as fast as a head goes under, not as a switch)
		b.hz = exp(lerpf(log(b.hz), log(minf(mind.value(r.low_pass), mind.value(r.get("dull", 20000.0)))), k)); b.db = lerpf(b.db, float(r.db) + mind.value(r.get("db_by", 0.0)), k); (b.lp as AudioEffectLowPassFilter).cutoff_hz = b.hz
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("ao " + id), b.db); if b.has("room"): (b.room as AudioEffectReverb).wet = mind.value(r.room); if r.has("size"): (b.room as AudioEffectReverb).room_size = mind.value(r.size)

# ------------------------------------------------------------------ in the game
func plug_ready(s) -> void:
	var gr := get_parent(); if gr == null: return
	ear.girl = gr.get("girl"); ear.bubbles = gr.get("bubbles"); ear.hour_fn = func() -> float: return s.clock.hours
	var sea = gr.get("sea"); if sea is SeaSurface: ear.wave_fn = func(x: float, z: float) -> float: return sea.fft.height_at(x, z) if sea.visible else 0.0
	var wr = gr.get("world_root"); ear.gale_fn = func() -> float: return pow(float(wr.sea_params().get("U10", 2.4)) / 0.836, 2.0 / 3.0) if is_instance_valid(wr) else 2.0
	ear.beasts_fn = func() -> Array: return _beasts(gr)
	ear.roof_fn = func() -> float: var k = gr.get("sky_share"); return 1.0 - float(k._sum[0]) / SkyShare.RAYS if k != null and is_instance_valid(k) else 0.0
	ear.rain_fn = func() -> float: var r = wr.get("rain") if is_instance_valid(wr) else null; return r.hard() if r != null and is_instance_valid(r) else 0.0
	for n in get_tree().root.find_children("*", "Node3D", true, false): _came(n)
	get_tree().node_added.connect(_came)      # (the fish of a place bring their own schools)
	ear.atlas_fn = func(): var c := get_tree().get_first_node_in_group("companions"); return c.get("atlas") if c != null else null
	if ear.bubbles != null: ear.bubbles.listen = true
	if SeaTouch.now != null: SeaTouch.now.went_in.connect(ear.went_in)
	var sp = gr.find_children("SandPlug", "Node", true, false); if not sp.is_empty(): ear.marks = sp[0].marks
## the sharks of a heap and the visitors of a place (blockout_heap.gd, blockout_visitor.gd)
func _beasts(gr) -> Array:
	var out := []; var l = gr.get("level"); if l == null or not "plugs" in l: return out
	for n in l.plugs:
		if not is_instance_valid(n): continue
		var h = n.get("heap"); if h != null: for a in h.sharks: out.append([a.body.pos, a.length])
		elif n is Node3D and n.get("on_way") != null: out.append([n.global_position, float(n.get("LENGTH"))])
	return out
func _came(n: Node) -> void:
	if n is FishSchool: ear.schools.append(n)
	elif n is VesselRig: ear.ship.ships.append(n)
	elif n is FieldKit: ear.kit = n
func plug_tick(dt: float, s) -> void:
	if not ready_: return
	var c := get_viewport().get_camera_3d(); if c != null: ear.eye = c.global_transform; ear.fov = c.fov
	if ear.grass == null: ear.grass = get_parent().get("grass")      # (the meadow is planted after everything has been plugged in)
	ear.tick(dt, s.clock.t, s)
	if tracking == "": play(dt, s.clock.t, ear.numbers, ear.said, ear.eye, ear.her)
	else: track.append([s.clock.t, ear.numbers.duplicate(), ear.said.duplicate(true), ear.eye, ear.her.duplicate()])

## one tick: numbers and happenings in, voices out (the sound lab calls it with a tick it has kept from the game)
func play(dt: float, t: float, numbers: Dictionary, said: Array, eye: Transform3D, her: Dictionary) -> void:
	var t0 := Time.get_ticks_usec(); _eye = eye; mind.tick(dt, numbers, t)
	for q: Array in said: mind.cue(q[0], q[1], q[2])
	_turn_knobs(dt)
	for g: Dictionary in mind.take(): _speak(g, t, her)
	var busy := 0
	for v: Dictionary in _voices:
		if v.till < t: continue
		busy += 1; if v.rides != "": v.p.global_position = (her[v.rides] as Vector3) + v.off + _eye.basis.z * LEAN
	stats.most = maxi(stats.most, busy)
	for b: String in _beds: _lay(b, dt, her)
	us = Time.get_ticks_usec() - t0

static func far(d: float) -> float: return clampf(-17.0 * log(maxf(d, 0.9) / HALF) / log(10.0), -60.0, 5.0)
func _speak(g: Dictionary, t: float, her: Dictionary) -> void:
	var at: Vector3 = her[g.rides] if g.rides != "" else g.at if g.at != Vector3.INF else _eye.origin; var db: float = g.db + (far(at.distance_to(_eye.origin)) - UNSEEN * (1.0 - SoundEar.inside(_eye, at, ear.fov)) if g.bus != "helmet" and (g.rides != "" or g.at != Vector3.INF) else 0.0); if db < -46.0: return
	var v: Dictionary = {}; var least: Dictionary = _voices[0]
	for q: Dictionary in _voices:
		if q.till < t: v = q; break
		if q.db < least.db: least = q
	if v.is_empty():
		if least.db > db: return
		v = least; stats.stolen += 1
	var row: Dictionary = bank.grains[g.of][g.i]; v.till = t + float(row.n) / bank.rate / g.rate + 0.03; v.db = db; v.rides = g.rides; v.off = (g.at - at) if g.rides != "" and g.at != Vector3.INF and g.at.distance_squared_to(at) < 1.0 else Vector3.ZERO
	var p: AudioStreamPlayer3D = v.p; p.stream = _piece(g.of, g.i, row); p.bus = "ao " + String(g.bus); p.pitch_scale = g.rate; p.volume_db = db; p.global_position = at + v.off + _eye.basis.z * LEAN; p.play(); stats.played += 1
func _piece(of: String, i: int, r: Dictionary) -> AudioStreamWAV:
	var key := of + str(i); if _cut.has(key): return _cut[key]
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = int(bank.rate); w.stereo = false; w.data = (_packs[of] as PackedByteArray).slice(int(r.at) * 2, (int(r.at) + int(r.n)) * 2); _cut[key] = w; return w

## coming near it sounds higher, going away lower (a cut of the camera is no flight)
func bend_(id: String, gap: float, dt: float, how: float) -> float:
	var w: Array = _went[id]; var v: float = (gap - w[0]) / dt if w[0] >= 0.0 else 0.0; w[0] = gap; w[1] = lerpf(w[1], v if absf(v) < 14.0 else 0.0, 1.0 - exp(-dt / 0.07)); return 1.0 / (1.0 + w[1] / PASSING * how)
## a bed's lanes: one stretch fades out under the next, equal in power; the lanes stand left and right of the ear and never play the same place, so the sea is wide
var _owed := {}
func _lay(b: String, dt: float, her: Dictionary) -> void:
	var m: Dictionary = mind.beds[b]; _owed[b] = float(_owed.get(b, 0.0)) + dt; if not m.now: return
	dt = _owed[b]; _owed[b] = 0.0; var r: Dictionary = mind.book.beds[b]; var db: float = m.db; var home := _eye.origin; if r.has("at"): home = her.get(r.at, home); db += far(home.distance_to(_eye.origin))
	var bend := 1.0
	if r.has("passes"): bend = bend_(b, home.distance_to(_eye.origin), dt, float(r.passes))
	var ahead := (home - _eye.origin + _eye.basis.z * LEAN).normalized() if r.has("at") else -_eye.basis.z
	for k in m.lanes.size():
		var l: Dictionary = m.lanes[k]; var q: Dictionary = _beds[b][k]
		if l.fresh:
			var was = q.a; q.a = q.b; q.b = was; q.fade = 0.0; q.len = l.fade; q.a.stop(); q.a.stream = _files[l.file.file]; q.a.volume_db = -80.0; q.a.pitch_scale = 1.0; q.from = l.from; q.run = l.left
		if db <= -58.0 and not l.fresh and not q.a.playing and not q.b.playing: q.fade = minf(q.fade + dt / q.len, 1.0); continue
		q.fade = minf(q.fade + dt / q.len, 1.0); var side: float = (0.0 if m.lanes.size() == 1 else (k * 2.0 - 1.0) * 2.2 * float(r.wide)); var at: Vector3 = _eye.origin + ahead + _eye.basis.x * side
		var own := db + float(l.get("sway", 0.0)); var on := db > -58.0; if on and not q.a.playing and q.a.stream != null: q.a.play(minf(float(q.from) + maxf(float(q.run) - float(l.left), 0.0), float(l.file.s) - 0.1))      # what nobody hears is not played
		if not on and q.a.playing: q.a.stop(); q.b.stop()
		q.a.global_position = at; q.b.global_position = at
		if r.has("pitch"): var turn := clampf(float(l.rate) * bend, 0.3, 2.4); q.a.pitch_scale = turn; q.b.pitch_scale = turn
		q.a.volume_db = maxf(own + linear_to_db(maxf(sin(q.fade * PI * 0.5), 1e-4)), -80.0) if on else -80.0; q.b.volume_db = maxf(own + linear_to_db(maxf(cos(q.fade * PI * 0.5), 1e-4)), -80.0) if on else -80.0
		if q.fade >= 1.0 and q.b.playing: q.b.stop()
