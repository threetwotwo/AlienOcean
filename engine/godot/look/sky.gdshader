// Sky 0.2.1 (engine thread; 0.2.1: the moons' night face, MoonCap; 0.2.0: the night sky, M_Stars, in look/sky_stars.gdshaderinc; 0.1.1: twilight dome = the shape with the sun held at 1 deg, scaled to the clock's twilight sky_lux): the Unreal sky's drawn bodies, ported, over a clear-air dome.
// Sun disc + corona: SUN_HLSL (sun_v184) as is: limb-darkened disc carrying the sun's whole light, drawn x5.29
// (2.8 deg), air extinction per band (0.0862, 0.1665, 0.2961) x air mass, masked by the moons.
// Moons A and B: MOON_HLSL as is: Lommel-Seeliger face, maria noise, planetshine, soft edge; lit by the true sun;
// at night the face held at MoonCap (exposed), its night tint (MoonBlue, MoonTint) and MoonSat (0.2.1).
// Dome: stand-in for Unreal's SkyAtmosphere (an engine feature, not our code): Rayleigh + sea-salt single scatter,
// scaled by the clock so the sky's light on the ground is the clock's sky_lux (sky_norm, from WorldRoot).
// Night sky: STARS_HLSL (M_Stars) in look/sky_stars.gdshaderinc, added over everything as in Unreal (an additive cube);
// above water only, and not in the radiance cubemap passes (a star is measured in screen pixels).
// Output in nits (background_intensity 1, physical light units).
shader_type sky;
render_mode use_debanding;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float sun_toa = 128000.0;
uniform float sun_size = 5.288461538461538;
uniform float corona = 1.0;
uniform vec3 moon_a_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 moon_b_dir = vec3(0.0, -1.0, 0.0);
uniform float moon_a_deg = 2.75;
uniform float moon_b_deg = 2.25;
uniform float moon_a_kelvin = 4100.0;   // MI_MoonA/B Tint = planck(moon) / planck(sun), luminance 1
uniform float moon_b_kelvin = 6500.0;
uniform vec3 moon_a_night = vec3(1.0);   // MoonTint after moon_tint_mix (v41/v83): the night colour, luminance kept
uniform vec3 moon_b_night = vec3(1.0);
uniform float moon_cap = 3.0;            // MoonCap (v25/v86): the highlands' brightness at night, exposed units
uniform float moon_blue = 0.2;           // MoonBlue (v37)
uniform float moon_sat = 0.5;            // MoonSat (v86): how much colour the night face keeps
uniform float night_cut = 0.0;           // NightCut (v83: 0)
uniform float moon_a_albedo = 0.12;
uniform float moon_b_albedo = 0.20;
uniform float maria = 0.3;
uniform float planetshine = 2e-4;
uniform float moon_edge = 1.5;
uniform vec3 dome_sun = vec3(0.0, 1.0, 0.0);   // the sun for the dome's shape: lifted to >= 1 deg (twilight stand-in)
uniform float sky_norm = 1.0;           // set by the driver: dome scale so its ground light = clock sky_lux
uniform float sea_nits = 0.0;           // below the horizon: the sea, seen from above (flat grey: before sea_deep_nits)
uniform vec3 sea_deep_nits = vec3(0.0); // the far sea's own light just above it (open ocean Rrs x Ed, nits; WorldRoot), 0 = flat sea_nits
uniform float sky_oc_beam = 1.0;        // the share of the clear sky's direct beam that cloud cover lets through (WorldRoot)
// Under water, the sky Godot's lighting reads (the radiance cubemap: SDFGI's escaping rays) is the water's own light field at
// water_zref, not the air above: two uniform hemispheres whose irradiance on a normal is exactly w_fill(z_ref, up)
// (look/water_physics.gdshaderinc): the sky's light through the water from above, the sand's bounce from below. Set by WorldRoot.
uniform float under_k = 0.0;            // 1 = the eye is under water
uniform vec3 under_down = vec3(0.0);    // nits, the upper hemisphere (Ek(z_ref) / pi)
uniform vec3 under_up = vec3(0.0);      // nits, the lower hemisphere (Eu(z_ref) / pi)
// (perf thread, 28 Nov) The radiance cubemap is rebuilt only when this material changes, not every frame: Godot re-renders and
// re-filters a sky that reads the built-in time on every frame (servers/rendering/renderer_rd/environment/sky.cpp: uses_time ->
// dirty), yet only the stars move with time and they are never drawn into the cubemap (!AT_CUBEMAP_PASS). So the stars' clock
// is the global sky_time (WorldRoot sets it each frame; a global's change does not dirty the sky), and WorldRoot.apply() bumps
// sky_rev whenever the light changes, which marks the cubemap for a rebuild even where only global values moved.
// The same for the eye: Godot's built-in camera position also rebuilds the cubemap every frame the camera moves (uses_position),
// so the drawn sky reads the global sky_eye (the main camera, WorldRoot, every frame) and the cubemap pass reads cube_eye, a
// material value WorldRoot moves only when the eye has gone a few metres or changed height (setting it rebuilds the cubemap).
global uniform float sky_time;
global uniform vec3 sky_eye;
uniform vec3 cube_eye = vec3(0.0);
uniform float sky_rev = 0.0;

const vec3 EXT = vec3(0.0862, 0.1665, 0.2961);
#include "water_physics.gdshaderinc"   // water_y and the water's optics (the far sea below the horizon); before sky_stars
#include "sky_stars.gdshaderinc"

float airmass(float y) {
	float eld = degrees(asin(clamp(y, 0.0, 1.0)));
	return 1.0 / (clamp(y, 0.0, 1.0) + 0.50572 * pow(eld + 6.07995, -1.6364));
}
// Dome shape: Godot's own PhysicalSkyMaterial model (Preetham / three.js Sky, Godot's defaults), the closest Godot
// counterpart of Unreal's SkyAtmosphere; only its shape is used, the clock sets its brightness (sky_norm). One copy,
// shared with the water shaders (look/sky_dome.gdshaderinc); mirrored on the CPU in WorldRoot.dome().
#include "sky_dome.gdshaderinc"
#include "sky_overcast.gdshaderinc"
#include "hot_probe.gdshaderinc"
#include "sea_bathy.gdshaderinc"
global uniform vec3 water_sun_air;
global uniform float water_sun_lux;
global uniform float water_sky_nits;
vec3 dome(vec3 v, vec3 s) { return sky_dome_shape(v, s); }
float h31(vec3 q) { return fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	float m = 0.0, amp = 0.5;
	for (int i = 0; i < 4; i++) {
		vec3 q = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
		float a = mix(mix(h31(q), h31(q + vec3(1, 0, 0)), f.x), mix(h31(q + vec3(0, 1, 0)), h31(q + vec3(1, 1, 0)), f.x), f.y);
		float b = mix(mix(h31(q + vec3(0, 0, 1)), h31(q + vec3(1, 0, 1)), f.x), mix(h31(q + vec3(0, 1, 1)), h31(q + vec3(1, 1, 1)), f.x), f.y);
		m += amp * mix(a, b, f.z); p *= 2.03; amp *= 0.5;
	}
	return m;
}
// 0.3.0 (look thread, Gary's pick 4 Dec 22:40Z: moons x2 + follow, with the face upgrade): craters, bright ray craters and a
// soft halo. The face is now fixed to the disc (its own frame, not world space), so it no longer slides as the moon crosses.
// Craters: two scales of a 3D cell field on the face sphere, each cell maybe one crater: a darker bowl, a bright raised rim
// and faint ejecta; the bowl's slope tilts the normal so craters show relief near the terminator. Two young ray craters
// (as Tycho, Copernicus): bright floors and long thin rays. All albedo only scales by a mean near 1, so the moon's light
// and MoonCap stay as they were.
vec3 h33(vec3 q) { return fract(sin(vec3(dot(q, vec3(127.1, 311.7, 74.7)), dot(q, vec3(269.5, 183.3, 246.1)), dot(q, vec3(113.5, 271.9, 124.6)))) * 43758.5453); }
// returns (albedo factor, height gradient along the sphere x, y, z)
vec4 craters(vec3 nl, float F, float density) {
	vec3 q = nl * F;
	vec3 b = floor(q);
	float af = 1.0; vec3 g = vec3(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) for (int k = -1; k <= 1; k++) {
		vec3 cell = b + vec3(float(i), float(j), float(k));
		vec3 h = h33(cell);
		if (h.x > density) continue;
		vec3 cc = cell + 0.2 + 0.6 * h33(cell + 17.0);
		float r = 0.18 + 0.32 * h.y * h.y;
		vec3 dv = q - cc;
		float d = length(dv) / r;
		if (d > 1.8) continue;
		float bowl = 1.0 - smoothstep(0.0, 0.95, d);
		float rim = exp(-pow((d - 1.0) / 0.13, 2.0));
		float ej = (1.0 - smoothstep(1.0, 1.8, d)) * step(1.0, d);
		af *= 1.0 - 0.22 * bowl + 0.28 * rim + 0.06 * ej;
		// height: a bowl down to -1 at the centre, the rim up at d = 1 (dh/dd)
		float dh = 2.0 * d * step(d, 1.0) - 2.0 * (d - 1.0) / 0.13 * rim * 0.13 * 3.0;
		g += dh * dv / max(length(dv), 1e-5) * (0.35 + 0.65 * h.z);   // slope on the face: a crater's depth goes with its size
	}
	return vec4(af, g);
}
float ray_crater(vec3 nl, vec3 cdir, float seed, out float floor_k) {
	float ang = acos(clamp(dot(nl, cdir), -1.0, 1.0));
	vec3 a1 = normalize(cross(cdir, vec3(0.3, 0.9, 0.1)));
	vec3 a2 = cross(cdir, a1);
	float phi = atan(dot(nl, a2), dot(nl, a1));
	floor_k = 1.0 - smoothstep(0.03, 0.06, ang);
	float rays = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float w = sin(phi * (11.0 + 7.0 * fi) + seed * (3.1 + fi)) * sin(phi * (5.0 + 3.0 * fi) + seed * 1.7 + fi);
		rays += pow(max(w, 0.0), 6.0 + 4.0 * fi);
	}
	float reach = exp(-ang / (0.35 + 0.15 * fract(seed * 3.7)));
	return clamp(rays, 0.0, 1.0) * reach * smoothstep(0.05, 0.09, ang);
}
uniform float moon_craters = 1.0;   // 0 = the old plain face (style A/B)
uniform float moon_halo = 0.08;     // the halo's peak, a share of the lit face's brightness; 0 = off
uniform float moon_halo_w = 1.6;    // its width in disc radii
// 0.10.0 (30 Dec; Gary: "Both moons look pasted on"): the disc was one even brightness up to a knife's edge, and the light round it began at a tenth of that. Air and eye know no such step. In a mood (1) a moon is round (its rim darker than its middle),
// its edge melts into a ring of its own light, a thin veil before it lights up, a low one is redder and dimmer at its foot, and its glow spills a little over the edge of a cloud that hides part of it. 0 = as before
uniform float moon_in_air = 0.0;
global uniform vec3 moon_eye_to;     // where the camera looks: a moon near the picture's edge is drawn round, not drawn out long as a flat picture draws a ball (0 = off)
// the direction to ask the moon about, so that its disc is round in the picture
vec3 moon_round(vec3 v, vec3 c) {
	float vf = dot(v, moon_eye_to), cf = dot(c, moon_eye_to); if (vf < 0.15 || cf < 0.15) return v;
	vec3 o = v / vf - c / cf; o -= (c + moon_eye_to) * dot(o, c) / (1.0 + cf); return normalize(c + o * cf * sqrt(cf));
}
// 1 = a full moon, 0 = a crescent: how much of its lit half looks our way
float moon_full(vec3 c, vec3 s) { return smoothstep(0.30, 0.85, 0.5 - 0.5 * dot(c, s)); }
// one moon's face (MOON_HLSL), or -1 outside its disc
vec4 moon(vec3 v, vec3 c, float deg, float real_deg, float albedo, float kelvin, vec3 night_tint, vec3 s, float pix) {
	float R = radians(deg * 0.5);
	float a = acos(clamp(dot(v, c), -1.0, 1.0));
	if (a > R) return vec4(0.0);
	vec3 t1 = normalize(abs(c.y) < 0.9 ? cross(c, vec3(0, 1, 0)) : cross(c, vec3(1, 0, 0)));
	vec3 t2 = cross(c, t1);
	vec2 o = vec2(dot(v - c, t1), dot(v - c, t2)) / sin(R);
	float rr = clamp(length(o), 0.0, 1.0);
	vec3 n = normalize(-c * sqrt(1.0 - rr * rr) + t1 * o.x + t2 * o.y);   // the face toward us
	vec3 nl = vec3(o.x, o.y, sqrt(1.0 - rr * rr));                       // the same point in the disc's own frame
	float m = vnoise(nl * 3.0 + vec3(albedo * 40.0));
	float alb = albedo * mix(1.0 - maria, 1.0 + 0.5 * maria, smoothstep(0.35, 0.65, m));
	if (moon_craters > 0.0) {
		vec4 c1 = craters(nl, 5.0, 0.45);
		vec4 c2 = craters(nl, 13.0, 0.55);
		vec4 c3 = craters(nl, 31.0, 0.6);
		float fk; float fk2;
		float r1 = ray_crater(nl, normalize(vec3(-0.25, -0.55, 0.8)), 1.3 + albedo * 7.0, fk);
		float r2 = ray_crater(nl, normalize(vec3(0.35, 0.2, 0.92)), 4.7 + albedo * 3.0, fk2);
		float af = c1.x * c2.x * mix(1.0, c3.x, 0.7);
		af *= 1.0 + 0.55 * (r1 + 0.7 * r2) + 0.6 * (fk + fk2);
		alb *= mix(1.0, af / 1.02, moon_craters);
		vec3 gl = (c1.yzw + 0.6 * c2.yzw + 0.3 * c3.yzw) * moon_craters;
		gl -= nl * dot(gl, nl);                                            // along the sphere
		// the relief fades toward the limb (seen edge-on a tilted facet turned away read as dark specks along the rim)
		n = normalize(n - 0.2 * nl.z * (t1 * gl.x + t2 * gl.y - c * gl.z));
	}
	float mu0 = clamp(dot(n, s), 0.0, 1.0);
	float mu = clamp(dot(n, -v), 0.0, 1.0);
	float ls = 2.0 * mu0 / max(mu0 + mu, 1e-4);
	const vec3 LUM = vec3(0.2126, 0.7152, 0.0722);
	vec3 tint = s_planck(kelvin) / s_planck(5772.0);
	tint /= max(dot(tint, LUM), 1e-4);
	// v21: at night the drawn disc can carry the real moon's light (NightCut; 0 since v83 = the full drawn face)
	float dil = pow(real_deg / max(deg, real_deg), 2.0);
	float night = clamp((3.0 - log(max(site_lux, 1e-6)) / log(10.0)) / 3.0, 0.0, 1.0);
	float k = mix(1.0, pow(dil, night_cut), night);
	vec3 col = (alb / PI) * sun_toa * (ls + planetshine) * tint * k;
	// v25: at night the whole disc is scaled so its highlands sit at MoonCap (exposed), one factor so the maria keep
	// their contrast; v37 MoonBlue, v41 MoonTint (luminance kept), v86 MoonSat. By day nothing changes.
	float high = albedo / PI * sun_toa * k;
	float sc = (star_expo > 0.0) ? min(1.0, moon_cap / max(high * star_expo, 1e-9)) : 1.0;
	vec3 LightTint = s_planck(key_kelvin) / s_planck(5772.0);
	LightTint /= max(dot(LightTint, LUM), 1e-4);                      // light_colour(): luminance 1
	vec3 mt = night_tint / max(dot(night_tint, LUM), 1e-4);
	col *= mix(vec3(1.0), sc * mix(LightTint, vec3(1.0), moon_blue) * mt, night);
	float my0 = dot(col, LUM);
	col = mix(col, vec3(my0), (1.0 - clamp(moon_sat, 0.0, 1.0)) * night);
	// pix: one pixel's angle on the sky, taken in sky() before any branch (was fwidth(rr) here, after the early return
	// above: screen derivatives in a branch some pixels of the 2 x 2 quad skip are undefined, garbage on Metal at the rim)
	float soft = clamp((1.0 - rr) / max(pix / sin(R) * moon_edge, 1e-5), 0.0, 1.0);
	if (moon_in_air > 0.0) {
		float full = moon_full(c, s);      // (a crescent lies on the rim: that one keeps its light and most of its edge)
		col *= mix(1.0, mix(0.24, 1.16, pow(max(1.0 - rr * rr, 0.0), 0.5)), moon_in_air * full);
		soft = mix(soft, smoothstep(0.0, 1.0, clamp((1.0 - rr) / max(pix / sin(R) * moon_edge, mix(0.05, 0.15, full)), 0.0, 1.0)), moon_in_air);
	}
	return vec4(col * exp(-EXT * airmass(max(mix(c.y, v.y, 0.75 * moon_in_air), 0.0))), soft);
}
// the soft halo round a moon at night (the air's forward scatter near the disc, a little bloom): the lit face's mean
// brightness x the lit share seen from here, falling off over moon_halo_w disc radii; drawn only past the disc's edge
vec3 moon_halo_at(vec3 v, vec3 c, float deg, float albedo, float kelvin, vec3 night_tint, vec3 s) {
	float R = radians(deg * 0.5);
	float a = acos(clamp(dot(v, c), -1.0, 1.0));
	if ((a <= R && moon_in_air <= 0.0) || moon_halo <= 0.0) return vec3(0.0);
	float night = clamp((3.0 - log(max(site_lux, 1e-6)) / log(10.0)) / 3.0, 0.0, 1.0);
	if (night <= 0.0) return vec3(0.0);
	float lit = 0.5 * (1.0 - dot(s, c));
	float high = albedo / PI * sun_toa;
	float sc = (star_expo > 0.0) ? min(1.0, moon_cap / max(high * star_expo, 1e-9)) : 1.0;
	vec3 mt = night_tint / max(dot(night_tint, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
	if (moon_in_air > 0.0) {
		float o = max(a - R, 0.0) / R; if (o > 8.0) return vec3(0.0);
		// how much of the disc the clouds leave free, and what of its light a veil here throws on to us: a thin one more than clear air, a thick one none
		float half_ = 0.5 * R, seen = (sky_clouds(c).a + sky_clouds(normalize(c + vec3(0.0, half_, 0.0))).a + sky_clouds(normalize(c - vec3(0.0, half_, 0.0))).a) / 3.0, here = sky_clouds(v).a;
		float veil = here * (1.0 + 2.2 * (1.0 - here)), ring = max(0.42 * exp(-o / 0.20) + 0.17 * exp(-o / 0.85) + 0.05 * exp(-o / 3.2) - 0.0041, 0.0);
		// a crescent's light comes from its lit side only
		vec3 u = s - c * dot(s, c); ring *= mix(smoothstep(-0.9, 1.1, dot(v - c, u / max(length(u), 1e-4)) / R), 1.0, moon_full(c, s)); lit = max(lit, 0.45);
		return high * sc * mt * lit * night * moon_halo * moon_in_air * ring * mix(veil, seen, 0.22) * exp(-EXT * airmass(max(c.y, 0.0)));
	}
	float x = (a - R) / (R * moon_halo_w);
	return high * sc * mt * lit * moon_halo * night * (exp(-x) * 0.7 + 0.3 * exp(-x * 0.25) * 0.15) * exp(-EXT.g * airmass(max(c.y, 0.0)));
}
// 0.11.0 (1 Jan; the moons' "pasted on" holds for a low sun too: a white cut-out with a knife's edge): in a mood ("sun_in_air" 1) the sun's ball is round wherever it stands in the picture, its rim goes over into the light round it, and that light
// has the colour the air leaves it. Capped like the moons, or nothing of its gold is left on the film. 0 = as before, and always so in the mirror picture
uniform float sun_in_air = 0.0;
vec3 sun_glow(vec3 v, vec3 s, float R, vec3 light, float through) {
	float x = acos(clamp(dot(moon_round(v, s), s), -1.0, 1.0)) / R, out_ = max(x - 0.8, 0.0); vec3 hue = mix(vec3(1.0), light / max(dot(light, vec3(0.2126, 0.7152, 0.0722)), 1e-12), 0.95);
	float ball = 1.0 - smoothstep(0.66, 1.12, x), high = sqrt(clamp(1.0 - x * x, 0.0, 1.0));
	return (ball * mix(2.6, 11.0, high * high) * through + (1.8 * exp(-1.2 * out_) + 0.50 * exp(-0.30 * out_)) * mix(0.4, 1.0, through)) * hue / max(star_expo, 1e-9);
}
bool c_up(vec3 a, vec3 b) { return a.y > -0.05 || b.y > -0.05; }
void sky() {
	vec3 eye_p = AT_CUBEMAP_PASS ? cube_eye : sky_eye;   // the camera (see sky_eye above)
	vec3 v = EYEDIR;
	// 0.9.x (horizon line thread, 28 Nov): the sky above the horizon is worked out for EVERY pixel, before the branch on
	// v.y. It takes screen derivatives (the sun disc's edge, the stars, the planet, the moons' edges); inside the branch,
	// the 2 x 2 pixel quads that straddle the horizon ran it on some lanes only, and a derivative there is undefined:
	// Metal (Gary's Mac) returned garbage, the sun disc's edge test passed, and the full sun radiance lit a 1 px row
	// along the horizon (the pink line in Gary's playtest; lavapipe in the cloud happened to give sane values). Keep
	// every derivative in uniform control flow here.
	float pix = max(length(dFdx(v)) + length(dFdy(v)), 1e-6);   // one pixel's angle on the sky (rad)
	vec3 s = normalize(sun_dir);
	vec3 air = sky_overcast_air(dome(v, normalize(dome_sun)) * sky_norm, v);
	// at night the finish takes night_sky stops off all that stands in the sky (the stars are lifted for it in stars()): the clouds and the true air are lifted
	// the same, or the moonlit clouds would hang there as black cut-outs over their own bright mirror picture
	float lift = sky_mood_on > 0.0 ? exp2(night_sky * clamp((1.477 - log(max(0.18 / max(star_expo, 1e-12), 1e-9)) / log(10.0)) / 3.0, 0.0, 1.0)) : 1.0;
	air *= lift;
	vec3 col = air;
	float beam_k = sky_mood_on > 0.0 && sky_map_k.x > 0.0 ? sky_clouds(v).a : sky_oc_beam;      // what stands in front of the sun, the moons and the stars here: the drawn cloud itself, or the flat deck's share
	// sun disc + corona (SUN_HLSL)
	float th = acos(clamp(dot(v, s), -1.0, 1.0));
	float R = radians(0.2665 * sun_size);
	float px = max(fwidth(th), 1e-6);
	vec3 T = exp(-EXT * airmass(max(v.y, 0.0)));
	float x = th / R;
	float inside = clamp((R - th) / px + 0.5, 0.0, 1.0);
	float smu = sqrt(clamp(1.0 - x * x, 0.0, 1.0));
	float disc = (1.0 - 0.6 * (1.0 - smu)) / (0.8 * PI * R * R);
	vec3 t1 = normalize(abs(s.y) < 0.9 ? cross(s, vec3(0, 1, 0)) : cross(s, vec3(1, 0, 0)));
	vec3 t2 = cross(s, t1);
	float phi = atan(dot(v, t2), dot(v, t1));
	float sr = max(x, 1.0);
	float streak = 0.6 + 0.4 * pow(abs(cos(phi - 0.3)), 4.0) + 0.12 * sin(7.0 * phi + 1.3) + 0.08 * sin(13.0 * phi + 0.4) + 0.05 * sin(29.0 * phi + 2.1);
	float cor = corona * 1e-6 / (6.2831853 * R * R) * pow(sr, -3.0) * max(streak, 0.2) * clamp((7.0 - sr) / 2.0, 0.0, 1.0);
	vec3 va = v, vb = v; if (!AT_CUBEMAP_PASS) { va = moon_round(v, normalize(moon_a_dir)); vb = moon_round(v, normalize(moon_b_dir)); }
	vec4 ma = moon(va, normalize(moon_a_dir), moon_a_deg, 0.52, moon_a_albedo, moon_a_kelvin, moon_a_night, s, pix);
	vec4 mb = moon(vb, normalize(moon_b_dir), moon_b_deg, 0.43, moon_b_albedo, moon_b_kelvin, moon_b_night, s, pix);
	float mask = (1.0 - ma.a) * (1.0 - mb.a);
	// the sun disc behind the cloud: its beam share (WorldRoot sky_oc_beam, Kasten-Czeplak)
	vec3 sun_ = beam_k * (inside * disc + cor * vec3(1.0, 0.97, 0.92)) * sun_toa * T;
	if (!AT_CUBEMAP_PASS && sun_in_air > 0.0) sun_ = mix(sun_, sun_glow(v, s, R, sun_toa * T, beam_k), sun_in_air);
	if (s.y > -0.02) col += sun_ * mask;
	// B is nearer (18 km) than A (20 km): it covers A
	col = mix(col, air + ma.rgb * beam_k, ma.a * (1.0 - mb.a));   // the air in front of a moon still glows
	col = mix(col, air + mb.rgb * beam_k, mb.a);
	if (!AT_CUBEMAP_PASS && c_up(moon_a_dir, moon_b_dir)) col += (moon_in_air > 0.0 ? 1.0 : beam_k) * mask * (moon_halo_at(va, normalize(moon_a_dir), moon_a_deg, moon_a_albedo, moon_a_kelvin, moon_a_night, s)
		+ moon_halo_at(vb, normalize(moon_b_dir), moon_b_deg, moon_b_albedo, moon_b_kelvin, moon_b_night, s));
	if (!AT_CUBEMAP_PASS) col = max(col + beam_k * stars(v, eye_p, sky_time, s, normalize(moon_a_dir), normalize(moon_b_dir)), 0.2 * col);      // (the Milky Way's dust takes light away, never all of it: air stands before it)
	col += vec3(sky_rev * 0.0);   // keeps sky_rev a live uniform, so setting it marks the cubemap dirty
	if (AT_CUBEMAP_PASS && under_k > 0.5) { COLOR = v.y >= 0.0 ? under_down : under_up; }
	else if (v.y < 0.0) {     // 28 Nov: was -0.02, so the dome's own below-horizon light showed as a dark line between the drawn sea (to 400 m) and the sky
		// the far sea, past the camera's far plane (seen from height it is a wide band under the horizon: it read flat grey
		// over the reef, water surface thread 28 Nov): the sky in its mirror by Fresnel (the waves turn facets toward the eye,
		// RMS slope ~0.09, so the mirror sees a little higher than the flat sea would) + the deep's own blue through it
		if (dot(sea_deep_nits, vec3(1.0)) > 0.0) {
			float mu = clamp(-v.y + 0.09, 0.0, 1.0);
			float F = 0.02 + 0.98 * pow(1.0 - mu, 5.0);
			vec3 r = normalize(vec3(v.x, mu, v.z));
			// 28 Nov: the water's own light as look/sea_top draws it where nothing is drawn under it (the floor beyond from
			// sea_bathy at that point, faded on the way up, + Rrs x Ed): was the open ocean's blue everywhere, so over a
			// lagoon that goes on (no reef) a dark line sat between the drawn sea and the sky (Gary 28 Nov playtest "still a
			// slight seaming happening in the horizon")
			vec3 far_c = sea_deep_nits;
			float ch = eye_p.y - water_y;      // how high the eye is over the level
			if (ch > 0.0) {
				vec2 xz = eye_p.xz + v.xz * (ch / max(-v.y, 1e-4));
				float H = sea_bathy_depth(xz);
				vec3 Tg = refract(v, vec3(0.0, 1.0, 0.0), 1.0 / 1.333);
				float Lb = min(min(H, 60.0) / max(-Tg.y, 0.05), 400.0);
				vec3 c = w_c_obj();
				float Ed = water_sun_lux * max(water_sun_air.y, 0.0) + PI * water_sky_nits;
				vec3 rrs0 = mix(water_rrs, max(water_rrs, water_rrs_deep), sea_bathy_ss(20.0, 120.0, H));
				vec3 rrs = mix(rrs0, rrs0.z * vec3(0.03, 0.55, 1.0), sea_open_teal) * sea_open_gain;
				far_c = sea_bathy_sand(H) * exp(-c * Lb) + w_glow(Tg, 0.0, Lb) + rrs * Ed / 0.98 * (vec3(1.0) - exp(-(water_kd + water_ku) * H));
			}
			COLOR = F * sky_overcast_air(dome(r, normalize(dome_sun)) * sky_norm, r) + (1.0 - F) * far_c;
			float low = max(sqrt(2.0 * max(ch, 0.0) / 2.0e5) - 0.0045, 0.0);      // (look/sea_top: the edge as seen from high up)
			vec3 hz = normalize(vec3(v.x, 0.0015, v.z));          // the sea's last half degree melts into the horizon (look/sea_top)
			COLOR = mix(COLOR, sky_overcast_air(dome(hz, normalize(dome_sun)) * sky_norm, hz) * lift, sea_horizon_melt * (1.0 - smoothstep(0.0, 0.012 + 0.15 * low, -v.y - low)));
			// 29 Dec (Gary: "There is a very fine hairline at the horizon"): the drawn sea curves away (look/sea_waves SEA_CURVE_M), so its edge lies sqrt(2 h / R) under the level, two rows of a picture for an eye 2 m up.
			// Down to that edge there is only sky; far sea was painted into the gap, a thin dark line
			float bent = ch > 0.0 && !AT_CUBEMAP_PASS ? smoothstep(0.0, 1.0, ch) : 0.0;
			if (v.y > -sqrt(2.0 * max(ch, 0.0) * bent / 2.0e5)) COLOR = sky_overcast_air(dome(hz, normalize(dome_sun)) * sky_norm, hz) * lift;
		} else { COLOR = vec3(sea_nits); }
	}
	else COLOR = col;
	// stress-shot switch (look/hot_probe), off in play
	if (hot_probe > 0.0 && !AT_CUBEMAP_PASS) COLOR = hot_probe_paint(COLOR * water_exposure, v.y < 0.0 ? vec3(0.0, 1.0, 1.0) : vec3(1.0, 1.0, 0.0)) / max(water_exposure, 1e-12);
}
