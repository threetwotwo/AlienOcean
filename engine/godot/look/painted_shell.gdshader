// THE PAINTED SHELL (25 Dec 2026, thread "Design and build the ships"): made things in the sea: subs, robots, gear. Lacquer over colour, rubber, cloth and lining in one
// surface, lit by the same law as the girl's suit (look/girl_light.gdshader), so girl and machine read as one hand. No picture files: everything stands in the points.
// COLOR.rgb = square root of the linear colour, COLOR.a = how open the place is to light (1 = free); UV.x = roughness (below 0.5 = lacquer), UV.y = its own glow.
// UV.y below 0 = bare metal. baked > 0.5: two pictures made from the fine body lie on it by UV2 (tools/atlas/skin.py): tex_skin rgb = direction in the part's own axes, a = openness;
// tex_mark r = paint rubbed through, g = silt, b = ochre marks, a = 1 - dark marks. UV2 below 0 = a small part that keeps what stands in its points.
// two_tone > 0.5: a drawn line parts two colours, below y = line_at.x + line_at.y |x| the low colour, and one band goes round the body between z = band_z.x and band_z.y.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
#include "res://look/cabin_finish.gdshaderinc"
#include "res://look/ship_scars.gdshaderinc"
#ifdef WET      // the thing is out of the sea, and wet (adapters/godot/wet_body.gd)
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/wet.gdshaderinc"
#endif
uniform float two_tone = 0.0;
uniform vec4 plain : source_color = vec4(0.0);      // a > 0.5: one colour, for plain shapes that carry nothing in their points (stand-ins)
uniform vec3 paint_top : source_color = vec3(0.957, 0.667, 0.094);
uniform vec3 paint_low : source_color = vec3(0.969, 0.929, 0.847);
uniform vec3 paint_line : source_color = vec3(0.114, 0.345, 0.400);
uniform vec2 line_at = vec2(-0.34, -0.10);
uniform vec2 band_z = vec2(1.02, 1.34);
uniform float line_w = 0.032;
uniform float coat_k = 1.0;          // how much of the sea the lacquer mirrors
uniform float dust_k = 0.25;         // fine pale dust of the sea on what looks up
uniform float dry_r = 0.0;            // m from the part's middle inside which no dust falls: a closed cabin
uniform vec4 collar : source_color = vec4(0.27, 0.33, 0.39, 0.0);      // a > 0: matt paint against glare within that many metres (a * 4) of the part's middle, as on an aircraft before its window
uniform float lamp_k = 0.0;          // the glow of its lamps and dials, set by the rig
uniform float water_rim_k = 0.12;
uniform float rim_k = 0.25;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform float net_wrap = 0.35;
uniform float turn_k = 0.0;          // 1: a side that turns from the sun is dark already, its own shadow does not count again, as on the girl's suit; round bodies need it, or the light ends in rags
uniform float baked = 0.0;
uniform float halves = 0.0;          // 1 (tools/small_sub/paint.py): the picture holds how the fine skin's direction differs from the light body's own (sign * square root, 0.8 = full), and the side of x < 0 wears it mirrored
uniform sampler2D tex_skin : filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D tex_mark : filter_linear_mipmap_anisotropic, hint_default_white;
global uniform float sky_mirror;      // how much of that bright window there is: 1 by day and by moonlight, next to none under stars alone (a sky mood's "under" "mirror"): its white lay over Atlas and her pack like a film (Gary, 30 Dec)
uniform float window_k = 0.0;        // how clearly lacquer and metal mirror the sky's bright round window overhead (a diver sees the whole sky in it, 97 degrees wide)
uniform float deep_k = 1.0;      // how much deeper its coat stands in the shade of seams and of what is near (halves: tex_mark b)
uniform float hue_k = 0.0;           // so far does coloured paint keep the colour it has by day, 0 .. 1 (the ship sets it by how dark it is round it): at dusk the light has lost its red, an orange hull went grey brown in it and the sea's blue shine lay on top like tin (2 Jan 2027). White, black and bare metal stay in the sea's own light
const vec3 HUE_TO = vec3(3.0, 1.0, 0.2);    // ... the light it keeps it in: more red than daylight, because five metres of water and the evening's film take most of it again on the way to the eye
const vec3 HUE_W = vec3(0.18, 0.22, 0.28);  // ... and how bright the light counts for it: more, and by moonlight the hull outshone its own white tanks
const vec2 HUE_HAS = vec2(0.25, 0.7); const float HUE_LESS = 0.5;      // the more red the light still has (its share of red to blue: over .7 at the blue hour in the garden, .5 to .7 there by moonlight, next to none on open sand), the less the paint needs that help, down to half: with all of it the hull stood in the blue hour louder than her suit
vec3 own_light(vec3 l, float k) { return mix(l, dot(l, HUE_W) * HUE_TO, k * (1.0 - HUE_LESS * smoothstep(HUE_HAS.x, HUE_HAS.y, l.r / max(l.b, 1e-12)))); }
uniform float lac_k = 0.0;           // above 0: new lacquer. The sky's window stands in it small, bright and with an edge, and moves a little with the waves, instead of lying over everything that looks up as a pale wash
uniform float lac_r = 0.20; uniform float lac_at = 0.84; uniform float lac_w = 0.02;      // how soft its edge is, how high it begins, how far the waves move it
uniform float sun_k = 1.0;           // strength of the sun's own glint
uniform float room_k = 0.0;          // 1: under a roof the sun in its shade (turn_k, shade_k) is only as much as the place is open to the sea there (w_sea_at)
uniform float shade_k = 0.0;         // how much sun still finds its way into a shadow that lies on it (scattered by the water): a small body near the camera must not wear a hard cut shadow
uniform float finish = 0.0;         // 1: cloth and soft plastic show their seams, stitches and wear (look/cabin_finish.gdshaderinc)
varying vec3 v_fr;
varying vec3 v_metal;        // how much of it is metal; how far its paint keeps its own hue (hue_k); how open the sea lies round it (w_sea_round)
varying vec4 v_core;      // the ship's own: which way the glass ball's middle lies, seen from here, and how surely its frame stands between (1 = on the arch; the deck behind her gets the cabin's light through the glass, and keeps it)
varying float v_shine;      // 0 on what is as black as velvet (roughness 1 in the model): the wells behind the ship's displays
varying vec3 wpos;
varying vec3 v_at;
void vertex() {
	v_at = VERTEX; if (scar_k > 0.5 && dents_n > 0) { float bend, low; vec3 push, slope; scar_dent(VERTEX + part_at, NORMAL, step(0.61, UV.x) * step(-0.5, UV.y), 0.25, push, slope, bend, low); VERTEX += push + NORMAL * 0.004 * smoothstep(0.0, 0.01, length(push)) * step(abs(UV.x - 0.42), 0.004); }      // a dent is a real hollow, in its shadow too; the painted 03, a skin of its own (roughness 0.42), is lifted a little there, or the hull comes through it
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(wpos);
}
float past(float v) { return clamp(v / max(fwidth(v), 1e-5) + 0.5, 0.0, 1.0); }
void fragment() {
	vec3 base = COLOR.rgb * COLOR.rgb; float open = COLOR.a; vec2 sur = UV;
	if (plain.a > 0.5) { base = plain.rgb; open = 1.0; sur = vec2(0.45, 0.0); }
	float gloss = 1.0 - smoothstep(0.3, 0.6, sur.x); v_shine = 1.0 - smoothstep(0.96, 0.99, sur.x);
	if (two_tone > 0.5) {
		float f = v_at.y - line_at.x - line_at.y * abs(v_at.x); float e = line_w * 0.8;
		base = mix(paint_top, paint_line, past(v_at.z - band_z.x + e) * past(band_z.y + e - v_at.z));
		base = mix(base, paint_low, past(v_at.z - band_z.x) * past(band_z.y - v_at.z));
		base = mix(base, paint_line, past(line_w - f)); base = mix(base, paint_low, past(-f));
	}
	float metal = step(sur.y, -0.5); sur.y = max(sur.y, 0.0); float rub = 0.0; float silt = 0.0;
	if (baked > 0.5 && UV2.x >= 0.0) {
		vec4 k = texture(tex_skin, UV2); vec4 m = texture(tex_mark, UV2); vec3 d = k.rgb * 2.0 - 1.0;
		if (halves > 0.5) { d = d * abs(d) * 0.8; if (v_at.x + part_at.x < 0.0) d.x = -d.x; d += normalize(transpose(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); }
		NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * d, 0.0)).xyz);
		open = k.a; rub = m.r; silt = m.g; base = halves > 0.5 ? mix(base, base * base / max(max(base.r, base.g), 0.02), m.b * deep_k) : mix(base, vec3(0.83, 0.34, 0.03), m.b); float ink = 0.5 - m.a; base = mix(base, vec3(0.045, 0.065, 0.085), clamp(ink / max(fwidth(m.a), 0.02) + 0.5, 0.0, 1.0));
	}
	float kind = sur.x; base = mix(base, mix(base, vec3(0.27, 0.30, 0.32), 0.75), rub); metal = max(metal, rub * 0.6); base = mix(base, vec3(0.20, 0.19, 0.12), silt * 0.55); sur.x = mix(sur.x, 0.75, silt * 0.8);
	if (scar_k > 0.5) ship_scars(v_at + part_at, normalize(transpose(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), open, kind, mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX), normalize(vec3(0.0, 1.0, 0.0) * mat3(MODEL_MATRIX)), NORMAL, base, sur.x, metal);
	v_core = vec4(0.0); if (halves > 0.5) { vec3 c_ = -(v_at + part_at); float far_ = length(c_); v_core = vec4(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (c_ / max(far_, 0.01)), smoothstep(1.285, 1.305, far_) * smoothstep(1.75, 1.55, far_) * smoothstep(0.46, 0.32, abs(dot(c_, vec3(0.0, -0.469, 0.883)) + 0.05))); }      // (the arch leans back 28 degrees: tools/small_sub/chassis.py LEAN)
	gloss = 1.0 - smoothstep(0.3, 0.6, sur.x); gloss = max(gloss, metal * 0.9);
	if (collar.a > 0.0) { float k = past(collar.a * 4.0 - length(v_at)); base = mix(base, collar.rgb, k); sur.x = mix(sur.x, 0.9, k); gloss *= 1.0 - k; }
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (finish > 0.5) {
		vec3 lean = vec3(0.0), own = normalize(transpose(mat3(MODEL_MATRIX)) * nw); cabin_finish(v_at + part_at, own, open, base, sur, lean);
		if (dot(lean, lean) > 0.0) { nw = normalize(mat3(MODEL_MATRIX) * (own + lean - own * dot(own, lean))); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz); }
	}
	float dust = dust_k * smoothstep(0.55, 1.0, nw.y) * open * step(dry_r, length(v_at)); base = mix(base, vec3(0.60, 0.56, 0.46), dust * 0.5);
#ifdef WET
	float wet_f = 0.0, wet_b = 0.0, above_ = wet_over(wpos, INV_VIEW_MATRIX[3].xyz); if (above_ > 0.0 && length(v_at) > dry_r) {      // what the sea or the rain left on it (look/wet.gdshaderinc)
		vec3 nb_ = normalize(transpose(mat3(MODEL_MATRIX)) * nw), up_ = normalize(vec3(0.0, 1.0, 0.0) * mat3(MODEL_MATRIX)); float px_ = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); px_ /= max(sqrt(clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 0.35);
		WetSkin q = wet_skin(v_at + part_at, nb_, up_, smoothstep(0.45, 0.75, sur.x) * (1.0 - metal), px_); wet_f = q.film * above_; wet_b = q.edge * above_; dust *= 1.0 - q.held;
		base = mix(base, base * (0.42 + 0.35 * base), q.deep * above_);      // (light that goes in comes out less often, and deeper: Lekner & Dorf 1988)
		vec3 tilt_ = mat3(MODEL_MATRIX) * q.lean; base *= 1.0 - above_ * q.bead * (0.10 + 0.62 * smoothstep(0.35, 0.95, q.edge) * clamp(0.55 - 0.45 * tilt_.y, 0.0, 1.0) - 0.30 * smoothstep(0.1, 0.5, -tilt_.y) * (1.0 - smoothstep(0.55, 0.9, q.edge)));      // (a drop is a lens: it gathers the sky's light on its lower half, inside a dark rim)
		nw = normalize(nw + mat3(MODEL_MATRIX) * (q.lean * above_)); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz); sur.x = mix(sur.x, 0.10, wet_f); base *= mix(vec3(1.0), vec3(0.60, 0.50, 0.42) + 0.25 * base, q.sheet * above_);      // (under a whole sheet of water the paint is deeper: one sees where the wave has just been)
	}
#endif
	SPECULAR = 0.0; ALBEDO = base; ROUGHNESS = mix(clamp(sur.x, 0.2, 0.9), 0.8, dust);
	float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float sa = screen_ao(SCREEN_UV); vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float fres = 0.04 + 0.60 * pow(1.0 - nv, 4.0);
	float top_ = max(base.r, max(base.g, base.b)), own_ = hue_k * (1.0 - metal) * (1.0 - min(base.r, min(base.g, base.b)) / max(top_, 0.02)) * smoothstep(0.10, 0.40, top_); v_metal = vec3(metal, own_, 1.0);
	vec3 rim = (gloss * coat_k * fres * (1.0 - dust) * w_fill_at(z, 0.5 + 0.5 * r.y) + water_rim_k * v_shine * pow(1.0 - nv, 3.0) * w_fill_at(z, 1.0)) * open;
	// the mirror: sky window above, open water level, sand below; metal takes it in its own colour, lacquer only a little of it
	float lacq = gloss * (1.0 - metal) * step(0.001, lac_k), rr = mix(sur.x, lac_r, lacq), waves = sin(dot(wpos, vec3(1.9, 0.0, 1.1)) + TIME * 0.9) + sin(dot(wpos, vec3(-1.3, 0.7, 2.3)) - TIME * 1.3);
	float mid_ = mix(0.66, lac_at, lacq); float win = smoothstep(mid_ - 0.5 * rr, mid_ + 0.5 * rr, r.y + waves * lac_w * lacq) * window_k * mix(1.0, lac_k, lacq); float lo = clamp(-r.y, 0.0, 1.0); vec3 env = w_fill_at(z, 0.5 + 0.5 * r.y) * (0.6 + 6.0 * win * sky_mirror) * mix(mix(vec3(0.28, 0.74, 0.95), vec3(1.0), win * sky_mirror), vec3(0.75, 0.66, 0.52), smoothstep(0.05, 0.6, lo));
#ifdef WET      // out of the sea a thing mirrors the sky and the sea's face, and the sky lights it
	vec3 air_ = wet_sky(r); env = mix(env, air_ * mix(0.12, 1.0, above_), wet_air(above_, wpos, INV_VIEW_MATRIX[3].xyz));      // (under the line it hardly shines: water against lacquer mirrors an eighth of what air does)
#endif
	vec3 mirror = env * open * mix(gloss * window_k * (0.08 + 0.5 * pow(1.0 - nv, 4.0)), window_k * 0.9, metal) * mix(vec3(1.0), base * 1.2, metal); rim += mirror; rim = mix(rim, dot(rim, HUE_W) * HUE_TO * base / max(top_, 0.05), own_ * (1.0 - 0.4 * clamp(win, 0.0, 1.0))); ALBEDO = base * (1.0 - 0.65 * metal * min(window_k, 1.0));
	vec3 bounce = base * own_light(w_bounce_at(z, 2.0 * up - 1.0), own_) * open;
	if (water_fill_ao > 0.5) {
		rim *= w_sheen_here(w_fill_here(wpos, r, z, 0.5 + 0.5 * r.y), z, 0.5 + 0.5 * r.y);      // under a roof there is no bright window to mirror
		vec3 fr = w_fill_here(wpos, nw, z, up);
#ifdef WET
		fr = mix(fr, wet_fill(nw, up), wet_air(above_, wpos, INV_VIEW_MATRIX[3].xyz));
#endif
		vec3 here = w_sheen_here(fr, z, up); v_metal.z = room_k > 0.5 ? w_sea_at(wpos, here) : w_sea_round(here); bounce *= here; fr = own_light(fr, own_);
		AO = ao_reef(min(open, sa), fr, z, up);
		fr *= ao_own(AO, base, 1.0); v_fr = fr; ALBEDO *= fr; EMISSION = rim;
	} else { EMISSION = base * w_fill_at(z, up) * open + rim; AO = 0.0; }
#ifdef WET
	if (wet_f > 0.0) EMISSION += (air_ * (0.02 + 0.98 * pow(1.0 - nv, 5.0)) * wet_f + wet_glint(nw, (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz) * wet_b) * sa * open;      // the sky in the water's skin
#endif
	EMISSION += bounce * sa + base * sur.y * (0.35 * w_fill_at(z, 1.0) + vec3(lamp_k / max(water_exposure, 1e-12)));
}
void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z);
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
#ifdef WET
	float deep_ = water_y - wet_lit(wpos).y;      // (none of it on what stands out of the sea)
#else
	float deep_ = water_y - wpos.y;
#endif
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, deep_, water_sun_w, px, TIME, caustic_strength);
	// A lamp inside the ball throws no shadow, so it shone right through the arch: into the handholds on its back, and along its lips as a row of orange teeth, wherever a triangle happened to lean its way (1 Jan 2027)
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos) * (1.0 - v_core.w * smoothstep(0.15, 0.45, dot(LIGHT, v_core.xyz))); caus = 1.0; }
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0);
	float nl = dot(NORMAL, LIGHT); float ndl = clamp(nl, 0.0, 1.0);
	float at = LIGHT_IS_DIRECTIONAL ? mix(sun_att, 0.55, turn_k * (1.0 - smoothstep(0.08, 0.50, nl))) : sun_att; at = mix(at, 1.0, LIGHT_IS_DIRECTIONAL ? shade_k : 0.0); at = mix(sun_att, at, v_metal.z);
	vec3 lk = own_light(at * LIGHT_COLOR / PI * corr, LIGHT_IS_DIRECTIONAL ? v_metal.y : 0.0) / fr;
	DIFFUSE_LIGHT += clamp((nl + wrap_k) / (1.0 + wrap_k), 0.0, 1.0) * lk * caus;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT + max(net_wrap - ndl, 0.0) * lk * (caus - 1.0), vec3(0.0));
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	DIFFUSE_LIGHT += rim_k * pow(1.0 - nv, 3.0) * smoothstep(-0.3, 0.4, nl + 0.3 * (1.0 - nv)) * lk;
	float r2 = ROUGHNESS * ROUGHNESS; float shin = 2.0 / max(r2 * r2, 1e-3) - 2.0; vec3 h = normalize(LIGHT + VIEW);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(h, VIEW), 0.0, 1.0), 5.0);
	f = mix(f, 0.45, v_metal.x); SPECULAR_LIGHT += v_shine * sun_k * mix(0.18, 0.9, step(ROUGHNESS, 0.5)) * pow(clamp(dot(NORMAL, h), 0.0, 1.0), shin) * (shin + 8.0) / (8.0 * PI) * ndl * f * sun_att * LIGHT_COLOR * corr * caus;
}
