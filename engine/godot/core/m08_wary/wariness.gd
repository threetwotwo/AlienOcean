## M08 Wary, the shared rule 0.1.0 (open world map thread, 22 Dec 2026; grey garden test level): how near an animal lets
## her come. One number, reach(): the distance (m) at which it takes cover, from how fast she moves and how well it knows
## her. Engine-free. The school sim (M31) keeps its own flight distance per species; this is the same idea for animals that
## hide in a hole or a coral, or that visit a place, and it is what makes patience a skill (DESIGN.md: "approach, patience
## is the skill").
##
## Shape: reef fish flee from farther off the faster they are approached (flight initiation distance grows with approach
## speed: Ydenberg & Dill 1986; divers on reefs, Januchowski-Hartley et al. 2011) and let a diver nearer who has stayed calm
## beside them (habituation). The numbers in DEFAULTS are OUR GUESSES to be tuned by play, not measurements.
extends RefCounted

const DEFAULTS := {
	"fid_m": 3.5,        # m: reach at calm_v, before it knows her
	"calm_v": 1.2,       # m/s: at or under this she is calm (a slow kick; her cruise is 3.4)
	"still_k": 0.45,     # x fid when she hangs still
	"rush_k": 2.4,       # x fid at a sprint (5 m/s)
	"trust_k": 0.45,     # x reach once it knows her
	"trust_s": 25.0,     # s of calm company until it knows her
	"notice_m": 12.0,    # m: company counts inside this
	"trust_loss": 0.35,  # trust lost when all of them take cover at once
}
const SPRINT := 5.0

## The distance (m) at which she makes it take cover, moving at v m/s, for trust 0..1.
static func reach(v: float, trust: float, p: Dictionary) -> float:
	var calm: float = p.calm_v
	var k: float = lerpf(p.still_k, 1.0, v / calm) if v <= calm else lerpf(1.0, p.rush_k, clampf((v - calm) / (SPRINT - calm), 0.0, 1.0))
	return float(p.fid_m) * k * lerpf(1.0, p.trust_k, clampf(trust, 0.0, 1.0))

## Trust after dt of company at distance d and speed v. scared: the share of them that took cover this step.
static func company(trust: float, d: float, v: float, scared: float, dt: float, p: Dictionary) -> float:
	var t := trust - float(p.trust_loss) * scared
	if scared <= 0.0 and d < float(p.notice_m) and v <= float(p.calm_v): t += dt / float(p.trust_s)
	return clampf(t, 0.0, 1.0)
