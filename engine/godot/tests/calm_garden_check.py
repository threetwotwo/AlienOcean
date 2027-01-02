"""Measures two runs of the calm garden against sandboxes/calm_garden/PASS.md. Usage: calm_garden_check.py calm.json rushed.json"""
import json, os, sys
C, R = (json.load(open(a)) for a in sys.argv[1:3]); D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "calm_garden"); P = json.load(open(os.path.join(D, "profile.json"))); S = json.load(open(os.path.join(D, "scene.json"))); fails = []
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R)); clips = lambda q: {e[2].split("/")[0] for e in q["events"] if e[1] == "clip"}; late = [k for q in (C, R) for _, k in q["marks"] if k.startswith("late")]; gone = [any(k.startswith("through the door") for k in m) for m in (MC, MR)]
say("G1", not late and all(gone), f"both visitors swim in, through and out by the door {gone}; late: {late}")
say("G2", max(C["stuck_s"], R["stuck_s"]) <= 2 and max(C["cam_in_rock_s"], R["cam_in_rock_s"]) <= .5, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, something before the camera {C['cam_in_rock_s']:.1f} and {R['cam_in_rock_s']:.1f} s")
reach = MC["garden"] - MC["start"]; out = MC["door"] - MC["leave"]; run = best = bare = wide = 0; rest = quiet = 0
for r, rock in zip(C["rows"], C["rocks"], strict=True):
    run = run + .1 if min(r[6], r[7]) > 8 and MC["leave"] < r[0] < MC["door"] else 0; best = max(best, run)
    bare = bare + .1 if run and rock > 8 else 0; wide = max(wide, bare)
for r in C["rows"]:
    rest = rest + .1 if r[6] > 4 and MC["start"] < r[0] < MC["garden"] else 0; quiet = max(quiet, rest)
say("G3", 30 <= reach <= 90 and quiet >= 8 and 40 <= out <= 120 and best >= 10, f"start to the garden {reach:.0f} s, {quiet:.0f} s of it open water; garden to the door {out:.0f} s, {best:.0f} s of it without coral or fish within 8 m ({wide:.0f} s of them without rock too)")
told = {e[2]: e[0] for e in reversed(C["meeting"])}; say("G4", {"clownfish", "snapper"} <= clips(C) and {"greet", "met"} <= set(told), f"slow visitor filmed {sorted(clips(C))}; the snapper: {told}")
far = {e[2] for e in R["meeting"]}; say("G5", "hide" in far and not far & {"greet", "met"}, f"the snapper and the rushed visitor: {[(e[0], e[2]) for e in R['meeting']]} (its second chance: tests/run_grey_meeting.sh)")
say("G6", 180 <= C["secs"] <= 360, f"the slow visit takes {C['secs'] / 60:.1f} minutes")
ok, n = next(k for k in MC if k.startswith("solid")).split()[1::2]; say("G7", int(ok) >= .97 * int(n), f"{ok} of {n} corals stop a hand coming from above")
st = json.loads(next(k for k in MC if k.startswith("place"))[6:]); want = [len(S["stones"]), sum(len(q["at"]) for q in S["reef"]), sum(len(q["at"]) for q in S["soft"])]; say("G8", [st["stones"], st["corals"], st["soft"]] == want, f"stones, corals and shells, soft corals standing: {st['stones']}, {st['corals']}, {st['soft']} of {want}")
B = [json.load(open(os.path.join(D, q))) for q in P.get("beside", [])]; there = [json.loads(k[7:]) for k in MC if k.startswith("beside")]; want = [[len(q["stones"]), sum(len(k["at"]) for k in q.get("rubble", [])), sum(len(k["at"]) for k in q["reef"])] for q in B]; got = [[q["stones"], q.get("rubble", 0), q["corals"]] for q in there]
say("G8", got == want and all(os.path.exists(os.path.join(D, "../..", g[6:])) for q in B for g in q.get("ground", [])), f"what stands beside the level (way out): rocks, what fell off them, corals and moss: {got} of {want}, with their sand")
# The same game read .53 to .66 ms within two hours on one cloud machine (27 Dec 2026): over .6 is a question to be answered beside main on the same machine, only .9 is surely the code
p = C["place_ms"]; say("G10", p < .9, f"the place's own work {p:.2f} ms a tick" + ("" if p < .6 else ", OVER .60: time main on this machine now, one after the other; the difference is yours"))
print(f"    beside it the game's own, in every place ({C['game_ms']:.2f}: her bubbles, sand marks, sound), which G10 counted until 2 Jan 2027; with that {(C['place_ms'] + C['game_ms']) / C['atlas_ms']:.1f} x what Atlas takes in the same run (2.8 to 2.9 on 1 Jan, 3.7 on the 2nd before small groups thought less often)") if C["atlas_ms"] else None
print("    who takes it, ms a tick: " + ", ".join(f"{k} {v:.3f}" for k, v in sorted(C.get("parts", {}).items(), key=lambda q: -q[1]) if v >= .01))
say("G11", C["atlas_ms"] < .5, f"Atlas beside her {C['atlas_ms']:.2f} ms a tick more, {C['plugs_ms']:.2f} with the place" if C["atlas_ms"] else "no Atlas here")
sys.path.insert(0, os.path.join(D, "..", "..", "tools", "blockout")); import rooted; sand = rooted.g.Sand(D, P["ground"]); S = dict(S, stones=S["stones"] + [k for q in B for k in q["stones"]], reef=S["reef"] + [k for q in B for k in q["reef"]]); bad, n = rooted.check(S, sand); lie = rooted.touches(S, sand) + rooted.animals(S, sand); say("G12", not bad and len(lie) <= 4, f"{n - len(bad)} of {n} corals root on rock, {len(lie)} of them and of the large anemones lie on bare sand beside their stone (at most 4, rooted.py --seen); on sand (rooted.py --list): {[(r['file'], r['at']) for r in bad[:5]]}")
_, n, bare, where = next(k for k in MC if k.startswith("borrowed")).split(" ", 3); n, bare = int(n), int(bare); say("G13", n > 0 and bare == 0, f"{n - bare} of {n} corals borrowed from the Canyons have rock within .6 m (a wall gone from \"ledges\" takes its corals with it: \"forest\" in, gone); without: {where}")
print("fails:", fails); sys.exit(bool(fails))
