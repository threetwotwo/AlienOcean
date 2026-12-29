## Samples for the sound manifesto 1.0.0 (29 Dec 2026, sound thread): each sound of the game alone, driven by made numbers through the game's own system, as tracks for tools/sound/play_track.sh.
##   OUT=/tmp/s godot --headless --path . --script res://tools/sound/samples.gd        writes OUT/<name>.track and OUT/samples.txt (name, which beds and cues it holds)
extends SceneTree
const EYE := Vector3(0, -5.6, 2.4)
var S := {      # name: [seconds, its beds and cues, numbers by time, happenings by time]
	"reef_day": [9.0, "reef body,reef crackle,night crackle,snaps", func(_t): return {"reef": 0.6}, []],
	"reef_night": [9.0, "reef body,reef crackle,night crackle,snaps", func(_t): return {"reef": 0.6, "night": 1.0}, []],
	"reef_near": [10.0, "reef body,reef crackle,night crackle,snaps", func(t): return {"reef": smoothstep(1.0, 8.0, t)}, []],
	"breath_calm": [10.0, "breath in,breath out", func(_t): return {"work": 0.05}, [[0.4, "breath in", {"long": 1.7, "amp": 1.0}], [2.3, "breath out", {"long": 2.3, "amp": 1.0}], [5.2, "breath in", {"long": 1.7, "amp": 1.0}], [7.1, "breath out", {"long": 2.3, "amp": 1.0}]]],
	"breath_hard": [7.5, "breath in,breath out", func(_t): return {"work": 0.9}, [[0.3, "breath in", {"long": 0.8, "amp": 1.5}], [1.2, "breath out", {"long": 1.1, "amp": 1.5}], [2.5, "breath in", {"long": 0.8, "amp": 1.5}], [3.4, "breath out", {"long": 1.1, "amp": 1.5}], [4.8, "breath in", {"long": 0.8, "amp": 1.4}], [5.7, "breath out", {"long": 1.2, "amp": 1.4}]]],
	"bubbles": [9.0, "gulp,bubble,plip", func(_t): return {}, [[0.4, "gulp", {"mm": 14.0, "nth": 0.0}], [0.75, "gulp", {"mm": 9.0, "nth": 1.0}], [1.2, "gulp", {"mm": 8.0, "nth": 2.0}], [1.6, "bubble", {"mm": 4.0}], [1.8, "bubble", {"mm": 3.0}], [2.1, "bubble", {"mm": 2.0}], [3.6, "gulp", {"mm": 11.0, "nth": 0.0}], [4.0, "gulp", {"mm": 12.0, "nth": 1.0}], [4.6, "bubble", {"mm": 5.0}], [5.0, "bubble", {"mm": 2.5}], [6.4, "gulp", {"mm": 17.0, "nth": 0.0}], [6.9, "gulp", {"mm": 8.0, "nth": 1.0}], [7.2, "bubble", {"mm": 6.0}], [7.5, "bubble", {"mm": 3.0}]]],
	"strokes": [9.0, "stroke,kick,water past her: low,water past her: mid,water past her: high", func(t): return {"speed": 0.6 + 1.6 * smoothstep(0.0, 6.0, t)}, [[0.5, "stroke", {"pull": 0.9}], [1.2, "kick", {"kick": 0.8}], [2.2, "stroke", {"pull": 1.2}], [2.9, "kick", {"kick": 1.0}], [3.7, "stroke", {"pull": 1.6}], [4.3, "kick", {"kick": 1.4}], [5.0, "stroke", {"pull": 2.0}], [5.5, "kick", {"kick": 1.8}], [6.2, "stroke", {"pull": 2.4}], [6.7, "kick", {"kick": 2.2}], [7.3, "stroke", {"pull": 2.6}]]],
	"speed": [10.0, "water past her: low,water past her: mid,water past her: high", func(t): return {"speed": 6.0 * smoothstep(0.5, 5.0, t) * (1.0 - smoothstep(6.5, 9.5, t)), "turn": 1.2 * smoothstep(5.0, 5.6, t) * (1.0 - smoothstep(6.0, 6.8, t))}, []],
	"jets": [9.0, "jet water,jet motor,jets light,jets rest,water past her: low,water past her: mid,water past her: high", func(t): var on: float = smoothstep(1.0, 1.25, t) * (1.0 - smoothstep(6.0, 6.4, t)); return {"jet": on, "jet_want": 1.0 if t > 1.0 and t < 6.0 else 0.0, "speed": 4.8 * smoothstep(1.0, 3.0, t) * (1.0 - smoothstep(6.2, 8.6, t))}, []],
	"dive": [15.0, "goes in,gulp,bubble,reef body", func(_t): return {"deep": 0.8, "her_deep": 0.8}, [[0.5, "goes in", {"size": 0.12, "u": 1.5}], [4.5, "goes in", {"size": 0.45, "u": 3.2}], [9.5, "goes in", {"size": 1.0, "u": 6.0}]]],
	"out_and_in": [9.0, "comes out,goes in,sea from above,lapping,wind,water past her: low,water past her: mid,gulp,bubble,reef body,reef crackle,snaps,plip", func(t): var d: float = lerpf(3.0, -0.9, smoothstep(0.0, 2.2, t)) if t < 4.6 else lerpf(-0.9, 3.0, smoothstep(4.6, 6.4, t)); return {"deep": d, "her_deep": d, "speed": 2.5 if d > 0.0 and (t < 2.2 or t < 7.0 and t > 4.6) else 0.3}, [[1.65, "comes out", {"size": 0.7}], [5.0, "goes in", {"size": 0.7, "u": 4.0}]]],
	"above": [10.0, "sea from above,lapping,wind,wave laps", func(t): return {"deep": -0.5, "her_deep": -0.4, "swell": 0.06 * sin(t * 1.9), "lift": 0.06}, []],
	"wave_over": [11.0, "wave over,wave laps,reef body", func(t): return {"deep": 2.2, "her_deep": 2.4, "swell": 0.12 * sin(t * 1.35), "lift": 0.12}, []],
	"atlas": [10.0, "atlas fans,atlas turns", func(t): return {"atlas": 1.0, "atlas_go": 0.15 + 0.8 * smoothstep(3.5, 4.5, t) * (1.0 - smoothstep(6.5, 7.5, t)), "atlas_turn": 2.2 if fmod(t + 1.9, 2.9) < 0.3 else 0.2}, []],
	"fish": [9.0, "fish passes,school turns", func(_t): return {}, [[0.5, "fish passes", {"flick": 1.4}], [1.6, "fish passes", {"flick": 2.2}], [2.1, "fish passes", {"flick": 1.2}], [3.4, "fish passes", {"flick": 3.4}], [5.0, "school turns", {"many": 25.0}], [7.0, "school turns", {"many": 45.0}]]],
}
func _initialize() -> void:
	var out := OS.get_environment("OUT"); var list := ""
	for id: String in S:
		var q: Array = S[id]; var T: Array = []; var ev: Array = q[3].duplicate(true)
		for k in int(q[0] * 60):
			var t := k / 60.0; var N := {"deep": 6.0, "her_deep": 6.0, "speed": 0.0, "jet": 0.0, "jet_want": 0.0, "reef": 0.5, "night": 0.0, "swell": 0.0, "lift": 0.0, "force": 2.0, "work": 0.1, "turn": 0.0, "used": 0.0, "atlas": 0.0, "atlas_go": 0.0, "atlas_turn": 0.0}
			N.merge((q[2] as Callable).call(t), true); var top: float = EYE.y + N.deep; N.at_top = Vector3(0, top, 0); var her := Vector3(0, top - float(N.her_deep), 0); N.at_her = her; N.at_ear = EYE; var said := []
			while not ev.is_empty() and ev[0][0] <= t:
				var e: Array = ev.pop_front(); var at := her
				if e[1] in ["goes in", "comes out"]: at = Vector3(0, top, 0.6)
				if e[1] == "fish passes": at = EYE + Vector3([-1.8, 1.5, -0.8, 2.0][said.size() % 4 if ev.is_empty() else ev.size() % 4], 0.2, -0.8)
				if e[1] == "school turns": at = EYE + Vector3(1.2 if ev.is_empty() else -1.4, 0.3, -2.0)
				said.append([e[1], at, e[2]])
			T.append([t, N, said, Transform3D(Basis.IDENTITY, EYE), {"head": her + Vector3(0, 0.2, 0.3), "her": her, "hand": her + Vector3(0.5 if int(t) % 2 == 0 else -0.5, 0, 0), "atlas": EYE + Vector3(lerpf(-1.8, 1.8, smoothstep(3.5, 7.5, t)), 0.3, -1.6)}])
		var f := FileAccess.open(out + "/" + id + ".track", FileAccess.WRITE); f.store_var(T); f.close(); list += id + "\t" + String(q[1]) + "\n"
	var l := FileAccess.open(out + "/samples.txt", FileAccess.WRITE); l.store_string(list); l.close(); print("SAMPLES ", S.size()); quit()
