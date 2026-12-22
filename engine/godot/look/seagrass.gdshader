// Seagrass 0.2.0 (test level thread; tile blades: lagoon surfaces thread): instanced turtle-grass blades (adapters/godot/grass_field.gd), lit by the lagoon water like
// the seabed (water fill + the sun's beam with the light net), plus what the rock shader could not give grass:
// - sway: Thalassa v20.19 style/shaders.js flora law (sin 1.35 t / cos 1.05 t travelling over the meadow, 0.7 cross share),
//   weighted by height squared so the root stays put, plus a slow lean down the current;
// - bend map: the girl and the fish push blades away (Thalassa only parted kelp around its two submarines, as an ellipsoid
//   with no memory); here each pusher is a sphere with a fading trail, so grass closes back in behind her over ~1 s;
// - blade length kept while bending (the tip drops as it leans), light through the blade from behind (BACKLIGHT),
//   root-to-tip colour with darker roots (the meadow's own shade), per-blade hue;
// - far blades: thinned by distance and the survivors widened to keep coverage, so no blade is thinner than ~1.5 px
//   (6 mm blades shimmer as noise past a few metres otherwise).
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/caustics.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"

#define PUSHERS 32
uniform vec4 pushers[PUSHERS];
uniform vec4 push_bound = vec4(0.0, -1e6, 0.0, 0.0);   // a sphere around every active pusher: blades outside it skip the loop        // xyz world, w = radius x strength (0 = unused); written by GrassField each frame
uniform float sway_amp = 0.10;   // Gary 28 Nov "still read as sharp, needs more sway": doubled, slower (below)       // metres at the tip (Thalassa aMat.y scale for short grass)
uniform vec2 current_dir = vec2(0.8, 0.6);
uniform float current_lean = 0.07;    // metres of tip lean down the current
uniform float thin_start = 4.0;       // metres: beyond this, blades thin out
uniform float thin_end = 20.0;        // metres: at this distance one blade in 8 is kept; GrassField swaps to its far set here
uniform float set_share = 1.0;        // unused since 29 Nov (each blade's rank in COLOR.a decides; GrassField's tier sets)
uniform float min_px = 2.5;           // survivors never narrower than this many pixels (thinner lines alias into noise at half res)
uniform vec3 col_root : source_color = vec3(0.13, 0.27, 0.10);   // key frame v7c meadow: deep green roots
uniform vec3 col_mid : source_color = vec3(0.22, 0.45, 0.16);    // a calm mid green, not lime
uniform vec3 col_tip : source_color = vec3(0.40, 0.58, 0.24);
uniform vec3 col_old : source_color = vec3(0.50, 0.52, 0.28);    // aged, epiphyte-dusted tips
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
// key frame look (tools/lagoon_dress/kf_paint.py grass + the rig's add_sway): every blade droops, pale margins, browning tips
uniform float droop = 0.75;   // tape grass lies over downstream: arches, not spikes           // share of blade length the tip hangs over at rest (stiffness 1); the key frame meadow droops
uniform vec3 backlight_tint = vec3(0.55, 0.75, 0.30);   // light through the blade (A18: looking toward the sun, gate view, this yellow tint turned the meadow tan)
// tile blades (0.2.0, 22 Dec): 1 = each blade as the dressing tile drew it (GrassField reads tools/lagoon_dress/grass_blades.py's table):
// it stands up at the root, turns over the first bend_turn of its length to its own end angle (INSTANCE_CUSTOM.z, rad) and keeps it;
// sway and pushers turn it further, and the length is kept because the curve is integrated along the blade
uniform float tile_blades = 0.0;
uniform float blade_w = 0.016;        // the blade mesh's width (m) before the instance's own scale; GrassField writes it for tile blades
uniform float up_mix = 0.72;         // how far a blade's normal is bent toward up: 1 = the meadow lights as one surface, 0 = blade by blade
uniform float root_ao = 0.6;          // the meadow's own shade at the roots (1 = none)
uniform float bend_turn = 0.6;          // the share of its length a blade turns over (GrassField.BEND_TURN, TURN in grass_blades.py); 1 = one bow from root to tip
uniform float two_lit = 0.0;            // 1 = a leaf's two faces take the same light (thin, lit through); 0 = a leaf seen from its back face was lit from the sand below
uniform float edge_min = 0.0;           // 1 = a blade seen edge-on is still drawn min_px wide (it turned into a dark hair line)
uniform float root_dust = 0.0;          // share of sand tint on the lowest ~10 % of the blade (blind A11: dark stubs on the sand)
uniform vec3 root_dust_c : source_color = vec3(0.62, 0.60, 0.48);
uniform float blade_var = 0.4;          // lightness spread between blades (1 -+ half of it): single leaves read apart inside a dense meadow
uniform float tile_lum = 0.0;           // 1 = the blade's own colour sets its lightness too (young leaves in shade), 0 = the palette's lightness for every blade
uniform float tile_col_mix = 0.35;     // how much the dressing's own vertex colour sets the base (0 = palette only)
uniform float saturation = 1.0;       // kf_paint used 1.2; the Mac read lime and noisy (Gary 28 Nov), so the palette carries it
uniform vec3 col_margin : source_color = vec3(0.851, 0.902, 0.627);   // #d9e6a0 leaf margins
uniform vec3 col_brown : source_color = vec3(0.435, 0.416, 0.227);    // #6f6a3a age browning toward the tip

varying vec3 wpos;
varying float h01;
varying float hue;
varying float age;
varying vec3 tile_col;
varying float edge_u;

float bend_at(float h) { float a = 1.0 - min(h / bend_turn, 1.0); return 1.0 - a * a; }
vec3 bend_dir(vec2 b, float h) { float m = length(b); float a = m * bend_at(h); return vec3(m > 1e-5 ? b * (sin(a) / m) : vec2(0.0), cos(a)); }   // tangent: xz, up
vec3 bend_pos(vec2 b, float h) {      // integral of the tangent, 0..h (4-point Gauss)
	return h * (0.173927 * (bend_dir(b, h * 0.069432) + bend_dir(b, h * 0.930568)) + 0.326073 * (bend_dir(b, h * 0.330009) + bend_dir(b, h * 0.669991)));
}
float blade_rank(float phase) { return fract(phase * (61.8034 / 6.28318530718)); }   // GrassField.rank (same sum)
float hash11(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	// INSTANCE_CUSTOM: x = phase, y = stiffness 0.6..1.4, z = hue 0..1, w = blade length (m)
	h01 = UV.y;                        // 0 root .. 1 tip (blade mesh)
	edge_u = UV.x;                     // 0 / 1 on the two edges
	tile_col = COLOR.rgb;              // instance colour = the dressing tile's vertex colour (white = none)
	hue = tile_blades > 0.5 ? hash11(INSTANCE_CUSTOM.x * 3.17) : INSTANCE_CUSTOM.z;
	age = hash11(INSTANCE_CUSTOM.x * 7.31);
	float L = INSTANCE_CUSTOM.w;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;      // world_vertex_coords: MODEL_MATRIX = this blade's transform
	float dist = length(root - CAMERA_POSITION_WORLD);
	// distance thinning: keep share k of blades, widen the rest by 1/sqrt(k) (coverage kept), and never below min_px
	// (look thread, Gary 6 Dec: the meadow's green spread far too wide in the surface's reflection, and a false meadow from above)
	// an orthographic camera (the sea floor map's captures from 60 m up, adapters/godot/sea_floor_map.gd) has no distance: the
	// perspective metres-per-pixel read 60 m x 0.19 = 11 m a pixel there, so every blade was widened to metres and the meadow
	// printed into the floor map as huge green fans, which the mirror below and the water above then showed. Orthographic: the
	// blades all kept, each one map pixel wide (its pixel size from the projection alone), so the meadow covers the map where it
	// grows and nowhere else; the same pixel size for the caustics' filter.
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float k = ortho ? 1.0 : mix(1.0, 0.125, smoothstep(thin_start, thin_end, dist));
	float keep = step(blade_rank(INSTANCE_CUSTOM.x), k);   // GrassField.rank: the same blades survive in every distance set, so a set switch never pops
	float px = (ortho ? 1.0 : dist) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);    // metres per pixel at the blade
	bool tb = tile_blades > 0.5;
	float w0 = tb ? blade_w * length(MODEL_MATRIX[0].xyz) : 0.016;   // blade width (m): GrassField.BLADE_W, or the blade's own
	float widen = ortho ? max(1.0, px / w0) : max(1.0 / sqrt(k), min_px * px / w0);
	vec3 side = normalize(MODEL_MATRIX[0].xyz);
	vec3 wp = VERTEX + side * dot(VERTEX - root, side) * (widen - 1.0);        // VERTEX is already world here
	// tip offset (horizontal), then applied along the blade by height squared, length kept
	float f = h01 * h01;
	vec2 off = vec2(0.0);
	float stiff = INSTANCE_CUSTOM.y;
	if (sway_tau > 0.0) off = water_sway(root.xz, sway_tau / stiff);
	else {
	off.x += sin(TIME * 0.9 + root.z * 0.14 * 6.0 + root.y * 0.18 + INSTANCE_CUSTOM.x) * sway_amp / stiff;
	off.y += cos(TIME * 0.7 + root.x * 0.13 * 6.0 + root.y * 0.15 + INSTANCE_CUSTOM.x) * sway_amp * 0.7 / stiff;
	}
	if (!tb) off += normalize(current_dir) * current_lean * (0.7 + 0.6 * hash11(INSTANCE_CUSTOM.x));
	// rest droop: the tip hangs over along the blade's own facing (its curl), soft blades more, so the meadow reads as a
	// lying, overlapping mass like the key frame rather than stiff upright spikes
	vec3 fwd = MODEL_MATRIX[2].xyz; vec2 fd = fwd.xz;
	fd = length(fd) > 1e-4 ? normalize(fd) : normalize(current_dir);
	if (!tb) off += fd * L * droop * (0.6 + 0.8 * hash11(INSTANCE_CUSTOM.x * 1.93)) / stiff;
	vec3 tip = root + vec3(0.0, L, 0.0);
	if (tb) { vec3 rp = bend_pos(fd * INSTANCE_CUSTOM.z, 1.0) * L; tip = root + rp.xzy; }   // where this blade's tip rests
	if (keep > 0.5 && length(tip - push_bound.xyz) < push_bound.w + L) for (int i = 0; i < PUSHERS; i++) {
		vec4 p = pushers[i];
		if (p.w <= 0.0) continue;
		vec3 d = tip - p.xyz;
		float r = p.w + 0.5 * L;
		float dl = length(d.xz);
		float s = clamp(1.0 - length(d) / r, 0.0, 1.0);
		// strength fades with the weight too (not only the radius), so a pusher easing in or out never pops
		if (s > 0.0) off += d.xz / sqrt(dl * dl + 0.0225) * s * s * (3.0 - 2.0 * s) * L * 1.6 * clamp(p.w / 0.3, 0.0, 1.0);   // direction eases to 0 under the pusher, smoothly (no flip, no kink)   
	}
	if (tb) {
		vec2 bend = fd * INSTANCE_CUSTOM.z + off / (0.75 * L);                   // a tip offset as a turn: the tip moves ~0.75 L per radian
		float bm = length(bend);
		if (bm > 1.2) bend *= (1.2 + 0.35 * tanh((bm - 1.2) / 0.35)) / bm;       // never past flat; smooth, so no snap
		float tw = (hash11(INSTANCE_CUSTOM.x * 5.71) - 0.5) * 0.9;               // blades twist a little about their length
		vec3 across = normalize(vec3(side.x * cos(tw) - side.z * sin(tw), 0.0, side.x * sin(tw) + side.z * cos(tw)));
		vec3 bp = bend_pos(bend, h01) * L; vec3 bt = bend_dir(bend, h01);
		float u = dot(VERTEX - root, side);
		wp = root + bp.xzy + across * u * widen;
		if (edge_min > 0.5 && !ortho) {   // what is missing of min_px across the view goes on sideways to the view: none for a leaf seen flat
			vec3 cs = cross(bt.xzy, normalize(root + bp.xzy - CAMERA_POSITION_WORLD)); float cl = length(cs);
			if (cl > 1e-3) {
				cs /= cl; float seen = dot(across, cs);
				wp += cs * (seen < 0.0 ? -1.0 : 1.0) * (u / w0) * max(0.0, min_px * px - w0 * widen * abs(seen));
			}
		}
		NORMAL = normalize(cross(across, bt.xzy));
	} else {
		float ol = length(off);
		if (ol > 1e-5) off *= 0.92 * L * tanh(ol / (0.92 * L)) / ol;   // soft limit: saturates smoothly (a hard clamp is a kink = a snap)                                       // at most a near-flat blade
		float drop = L - sqrt(max(L * L - dot(off, off), 0.0));                        // the tip drops as it leans (length kept)
		wp.xz += off * f;
		wp.y -= drop * f;
	}
	if (keep < 0.5) wp = root;                                                     // thinned: a zero-area blade
	wpos = wp;
	VERTEX = wp;
	// soft normal: the blade face bent toward up, so a meadow lights as a volume, not as 6 mm mirrors
	vec3 nf = normalize(NORMAL);
	if (two_lit > 0.5) nf *= nf.y / sqrt(nf.y * nf.y + 0.1);   // the face toward the light, whichever way the leaf was built; eased to nothing at upright, so a swaying leaf never flips
	NORMAL = normalize(mix(nf, vec3(0.0, 1.0, 0.0), up_mix));   // velvet: the mass lights as one soft surface
	PORT_VIEW(wp);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
}

void fragment() {
	if (two_lit > 0.5 && !FRONT_FACING) NORMAL = -NORMAL;   // undo the engine's back-face flip: it turned the soft up normal down, to the warm sand
	MIRROR_CLIP(wpos)   // the planar mirror's cameras: nothing above the still level
	vec3 c = mix(col_root, col_mid, smoothstep(0.0, 0.45, h01));
	c = mix(c, mix(col_tip, col_old, step(0.72, age)), smoothstep(0.55, 1.0, h01));
	c *= 1.0 + blade_var * (hue - 0.5);
	c = mix(c, c * vec3(0.95, 1.05, 0.85), hue);
	// the dressing's own colour (kept luminance from the palette, so its root-to-tip shading stays)
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float tl = max(dot(tile_col, vec3(0.299, 0.587, 0.114)), 1e-3);
	vec3 tc = tile_col * lum / tl;
	c = mix(c, tc, tile_col_mix * step(dot(tile_col, vec3(1.0)), 2.97));
	c *= mix(1.0, clamp(tl / 0.262, 0.2, 1.8), tile_lum);   // 0.262 = the tiles' mean blade
	// kf_paint.grass: saturation 1.2, age browning toward the tip, pale warm margins
	float l2 = dot(c, vec3(0.299, 0.587, 0.114));
	c = max(mix(vec3(l2), c, saturation), vec3(0.0));
	c = mix(c, col_brown, age * smoothstep(0.6, 1.0, h01) * 0.45);
	float edge = 1.0 - smoothstep(0.0, 0.10, min(edge_u, 1.0 - edge_u));
	c = mix(c, col_margin, 0.25 * edge);
	c = mix(c, root_dust_c, root_dust * (1.0 - smoothstep(0.0, 0.15, h01)));
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.15;
	RIM = 0.35; RIM_TINT = 0.6;                                     // velvet sheen at grazing angles
	BACKLIGHT = c * backlight_tint * (0.3 + 0.7 * h01);   // light through the blade
	AO = mix(root_ao, 1.0, smoothstep(0.0, 0.7, h01));                 // the meadow's own shade at the roots
	AO_LIGHT_AFFECT = 0.6;
	float z = max(water_y - wpos.y, 0.0);
	if (water_fill_ao > 0.5) {
		AO = min(AO, screen_ao(SCREEN_UV));   // CORTAO when on (look/screen_ao.gdshaderinc)
		ALBEDO *= w_fill_ratio(z, 0.8);
	} else {
		EMISSION = ALBEDO * AO * w_fill(z, 0.8);
		AO = 0.0;
	}
}

void light() {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = (w_Td(z) / w_Td(water_zref));
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : length(wpos - INV_VIEW_MATRIX[3].xyz)) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun(wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
#ifdef AO_WATER_BOX
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = w_box_level(wpos) > -1e8 ? caustic_sun(wpos, w_box_level(wpos) - wpos.y, vec3(0.0, 1.0, 0.0), px, TIME, caustic_strength) : 1.0; }   // a local light (the test lamp): only the water between
#else
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }   // a local light (the test lamp): only the water between
#endif
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.8);
	// wrapped diffuse (thin blades take light on both faces) + the backlight path Godot adds from BACKLIGHT
	float nl = dot(NORMAL, LIGHT);
	float wrap = clamp((abs(nl) + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI * corr * caus / fr;
	// light through the blade when looking toward the sun
	float tr = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += BACKLIGHT * tr * ATTENUATION * LIGHT_COLOR / PI * corr * caus / fr;
}
