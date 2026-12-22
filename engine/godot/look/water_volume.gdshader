// Water volume 0.1.0 (sandbox thread, 11 Dec 2026): a box of water seen from outside or inside (an aquarium tank,
// later Haven's moon pool, a flooded room, a sub viewport), drawn on the box's back faces after the opaque pass.
// Same water model as the lagoon (look/water_physics.gdshaderinc globals water_a, water_b, water_kd): the scene behind
// the box is dimmed by exp(-c L) over the path L inside the box, plus light scattered toward the eye by the water
// (single scattering of the box's own top light, dimmed with depth by Kd). No second water model.
// Windows: faces marked in `glass_faces` are glass/acrylic of `glass_n`, `glass_thick` m, absorbing `glass_absorb` 1/m;
// the eye ray refracts at that flat face (the flat-port effect: things inside look ~1.33x nearer and larger), loses the
// two Fresnel reflections and is tinted by the pane's path length. The +y face is the water surface (n 1.333).
// The refracted ray's scene point is found by one reprojection step in screen space (labelled approximation: exact
// only for a flat scene behind; the error shows at fish edges as a small shift).
// Reflection of the room on the glass is drawn by the pane itself (adapters/godot/glass_pane.gd, Godot's own specular),
// so lights reflect as on every other surface. Output is in buffer units like the underwater view: nits x water_exposure.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;

#include "res://look/water_physics.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 half_size = vec3(1.0);          // the box's half extents (m), model space, centred on the origin
uniform float level_local = 1.0;             // the water's top in model space (<= half_size.y): air above it
uniform int glass_faces = 16;                // bits: 1 +x, 2 -x, 4 +y, 8 -y, 16 +z, 32 -z
uniform float glass_n = 1.49;                // acrylic 1.49, soda-lime float glass 1.52
uniform float glass_thick = 0.15;            // m
uniform vec3 glass_absorb = vec3(0.0);       // 1/m per band (Beer-Lambert): acrylic ~0; float glass greenish
uniform vec3 top_light = vec3(1.0);          // radiance of the box's top light just under the surface (nits, linear)
uniform vec4 tube = vec4(0.0);               // walk-through tunnel along the box's z: (x, y of its axis, outer radius, on) in model space
uniform float clarity = 1.0;                 // multiplies the water's scattering (filtered tank water < lagoon): 1 = the lagoon's
uniform float ripple_k = 3.0;               // x the base wavenumbers (1 = ~3 m waves; 3 = ~1 m, a show tank's pump chop)
uniform float ripple = 0.06;                 // surface slope of the small ripples (mirror break-up from below)
uniform bool show_path = false;              // check view: grey = metres of water / 10
// port view (18 Dec): what lies in the water is already drawn where the bent light shows it (look/port_view.gdshaderinc moves
// every lit vertex onto its air ray, depth = the true water path), so the screen's scene IS the refracted scene: no search.
// The tunnel's tube takes the straight scene (from near its axis the cross-section has no refraction; the axial part is the
// next step). The surface mirror seen from below reflects the tank analytically (floor / walls lit by the tank light), with no
// screen lookups (they showed coral and rock as orange blobs in the mirror).
uniform bool port_geom = false;

const float N_WATER = 1.333;

vec2 box_hit(vec3 ro, vec3 rd, vec3 h) {
	vec3 inv = 1.0 / rd;
	vec3 t0 = (-h - ro) * inv; vec3 t1 = (h - ro) * inv;
	vec3 tn = min(t0, t1); vec3 tf = max(t0, t1);
	return vec2(max(max(tn.x, tn.y), tn.z), min(min(tf.x, tf.y), tf.z));
}

int face_of(vec3 p, vec3 h) {
	vec3 q = abs(p) / h;
	if (q.x >= q.y && q.x >= q.z) return p.x > 0.0 ? 1 : 2;
	if (q.y >= q.z) return p.y > 0.0 ? 4 : 8;
	return p.z > 0.0 ? 16 : 32;
}

vec3 face_normal(int f) {
	if (f == 1) return vec3(1, 0, 0); if (f == 2) return vec3(-1, 0, 0);
	if (f == 4) return vec3(0, 1, 0); if (f == 8) return vec3(0, -1, 0);
	if (f == 16) return vec3(0, 0, 1); return vec3(0, 0, -1);
}

float fresnel_t(float cosi, float n1, float n2) {   // unpolarised transmission through one interface (exact Fresnel)
	float s = n1 / n2 * sqrt(max(1.0 - cosi * cosi, 0.0));
	if (s >= 1.0) return 0.0;
	float cost = sqrt(1.0 - s * s);
	float rs = (n1 * cosi - n2 * cost) / (n1 * cosi + n2 * cost);
	float rp = (n1 * cost - n2 * cosi) / (n1 * cost + n2 * cosi);
	return 1.0 - 0.5 * (rs * rs + rp * rp);
}

void fragment() {
	mat4 inv_model = inverse(MODEL_MATRIX);
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 frag_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 ro = (inv_model * vec4(cam_w, 1.0)).xyz;
	vec3 rd = normalize((inv_model * vec4(frag_w - cam_w, 0.0)).xyz);
	// the water's box: up to the surface level, not the whole mesh
	vec3 hc = vec3(half_size.x, 0.5 * (level_local + half_size.y), half_size.z);
	vec3 off = vec3(0.0, 0.5 * (level_local - half_size.y), 0.0);
	vec2 th = box_hit(ro - off, rd, hc);
	float tin = max(th.x, 0.0);
	// the opaque scene along the straight ray (metres from the eye)
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0); vp.xyz /= vp.w;
	float t_scene = length(vp.xyz);
	vec3 scene = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	bool none = th.y <= tin || t_scene <= tin + 1e-3;   // no water before the scene: pass the scene through
	ALPHA = 1.0;
	vec3 p_in = ro + rd * tin;
	int f = face_of(p_in - off, hc);
	bool inside = th.x < 0.0;
	// an eye inside the tunnel is in air: the water starts where the ray leaves the tube, through its curved acrylic
	bool in_tube = false; vec3 n_tube = vec3(0.0);
	if (inside && tube.w > 0.5) {
		vec2 o = ro.xy - tube.xy;
		if (dot(o, o) < tube.z * tube.z) {
			vec2 dd = rd.xy; float A = dot(dd, dd); float B = dot(o, dd); float C = dot(o, o) - tube.z * tube.z;
			float tc = (-B + sqrt(max(B * B - A * C, 0.0))) / max(A, 1e-6);
			tin = tc; p_in = ro + rd * tc; inside = false; in_tube = true;
			n_tube = -normalize(vec3(p_in.xy - tube.xy, 0.0));   // facing the eye, as a window face does
			none = th.y <= tin || t_scene <= tin + 1e-3;
		}
	}
	vec3 rw = rd; float trans = 1.0; vec3 tint = vec3(1.0);
	if (!inside) {
		vec3 n = in_tube ? n_tube : face_normal(f);
		float cosi = clamp(-dot(rd, n), 0.0, 1.0);
		if (in_tube || (glass_faces & f) != 0) {
			// air -> glass -> water: two interfaces, the pane's path, then the water's direction (the slab only offsets)
			vec3 rg = refract(rd, n, 1.0 / glass_n);
			float lg = glass_thick / max(-dot(rg, n), 0.05);
			tint = exp(-glass_absorb * lg);
			float cosg = clamp(-dot(rg, n), 0.0, 1.0);
			trans = fresnel_t(cosi, 1.0, glass_n) * fresnel_t(cosg, glass_n, N_WATER);
		} else trans = fresnel_t(cosi, 1.0, N_WATER);   // the open surface seen from above
		rw = refract(rd, n, 1.0 / N_WATER);
	}
	// where the refracted ray meets the scene: a short fixed-point search in screen space. March to a guess distance along
	// the refracted ray, look up the depth there, take the distance of what the screen shows as the next guess (3 steps,
	// starting from the straight ray's scene distance). One step was exact only for a flat scene behind; near rock seen
	// through a tunnel's curved wall split into offset "sheets" (coherence critique 12 Dec). Still a labelled screen-space
	// approximation: what is off screen or hidden behind something nearer can't be found.
	vec3 scene_r = scene; float t_r = t_scene - tin;
	bool port_done = port_geom && (in_tube || (glass_faces & f) != 0);
	// the tube's contents are drawn straight (no port solve for a cylinder yet), so the water path runs along the straight ray
	// too: with the refracted direction the box exit and the scene distance disagreed, every sideways ray "left through the
	// surface" into the mirror and the whole view outside the tunnel went to flat water (first port render, 18 Dec)
	if (port_geom && in_tube) rw = rd;
	if (!inside && !port_done) {
		float tg = max(t_scene - tin, 0.05);
		for (int it = 0; it < 3; it++) {
			vec3 q_w = (MODEL_MATRIX * vec4(p_in + rw * tg, 1.0)).xyz;
			vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q_w, 1.0);
			if (clip.w <= 0.0) break;
			vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
			if (!(all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0))))) break;
			float d2 = texture(depth_tex, uv).r;
			vec4 v2 = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d2, 1.0); v2.xyz /= v2.w;
			vec3 hit_m = (inv_model * vec4((INV_VIEW_MATRIX * vec4(v2.xyz, 1.0)).xyz, 1.0)).xyz;
			// only what lies beyond the water's entry can be seen through it: a lookup that lands on something on the
			// eye's side (a tunnel's seam ring, a window frame) is not a candidate (was: ghost copies of the seams)
			float along = dot(hit_m - p_in, rw);
			if (along <= 0.05) break;
			scene_r = textureLod(screen_tex, uv, 0.0).rgb;
			t_r = length(hit_m - p_in);
			if (abs(along - tg) < 0.02 * tg) break;   // converged
			tg = along;
		}
	}
	// the water path: to the scene point or out of the box, whichever comes first
	vec2 tw = box_hit(p_in - off + rw * 1e-4, rw, hc);
	float L = clamp(min(t_r, tw.y), 0.0, 1e3);
	bool exits_top = t_r > tw.y && face_of(p_in - off + rw * tw.y, hc) == 4;
	vec3 b = water_b * clarity;
	vec3 c = water_a + b;
	vec3 T = exp(-c * L);
	// in-scattered light: the top light dimmed by Kd to the mean depth of the path, scattered by b (isotropic share)
	float y_mid = (p_in.y + 0.5 * rw.y * L);
	float depth_mid = max(level_local - y_mid, 0.0);
	vec3 glow = top_light * exp(-water_kd * depth_mid) * b / max(c, vec3(1e-4)) * (1.0 - T) * 0.25 * water_exposure;
	vec3 behind = scene_r;
	if (exits_top && rw.y > 0.0) {
		// leaving through the surface from below: past the critical angle the surface is a mirror (total internal
		// reflection) of the tank's own inside. The reflected ray runs on from the surface point to the floor or a wall;
		// what it meets is looked up on screen (one reprojection, as for the refracted ray), the painted walls off screen
		// read black, and the water scatters along that second path. Round 4-6 showed the water's light here as a flat
		// bright ceiling that read as a box lid.
		// the surface is never still: small wind/pump ripples (a few crossing waves, slope ~ripple) tilt the mirror, so
		// the reflected tank breaks into moving pieces as it does in a real show tank
		vec3 p_s = p_in + rw * tw.y;
		vec2 xz = p_s.xz * ripple_k; float tm = TIME;   // ripple_k: wavenumber scale (pump/wind ripples ~0.5-1 m long)
		vec2 sl = ripple * (vec2(cos(xz.x * 2.1 + tm * 1.3), 0.0) + vec2(0.0, cos(xz.y * 2.7 - tm * 1.1))
			+ 0.6 * vec2(0.7, 0.7) * cos(dot(xz, vec2(1.9, 2.3)) * 1.7 + tm * 1.7)
			+ 0.4 * vec2(-0.5, 0.86) * cos(dot(xz, vec2(-2.9, 4.8)) * 1.3 - tm * 2.3));
		vec3 ns = normalize(vec3(sl.x, -1.0, sl.y));   // the surface normal facing down into the water
		float tt = fresnel_t(clamp(-dot(rw, ns), 0.0, 1.0), N_WATER, 1.0);
		vec3 rr = reflect(rw, ns); rr.y = min(rr.y, -1e-3);
		float L2 = clamp(box_hit(p_s - off + rr * 1e-4, rr, hc).y, 0.0, 1e3);
		vec3 s2 = vec3(0.0);
		if (port_geom) {
			// what the mirrored ray meets, analytically: the sand floor under the tank light (dimmed by Kd to the floor, a
			// pale floor's share), or the dark painted walls (their scattered light is glow2's)
			vec3 pe = p_s + rr * L2;
			bool floor_hit = face_of(pe - off, hc) == 8;
			float dfl = max(level_local - pe.y, 0.0);
			s2 = floor_hit ? top_light * exp(-water_kd * dfl) * 0.35 * water_exposure : vec3(0.0);
		}
		vec4 clip2 = PROJECTION_MATRIX * VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(p_s + rr * L2, 1.0)).xyz, 1.0);
		if (!port_geom && clip2.w > 0.0) {
			vec2 uv2 = clip2.xy / clip2.w * 0.5 + 0.5;
			if (all(greaterThan(uv2, vec2(0.0))) && all(lessThan(uv2, vec2(1.0)))) {
				float d3 = texture(depth_tex, uv2).r;
				vec4 v3 = INV_PROJECTION_MATRIX * vec4(uv2 * 2.0 - 1.0, d3, 1.0); v3.xyz /= v3.w;
				vec3 hit2 = (inv_model * vec4((INV_VIEW_MATRIX * vec4(v3.xyz, 1.0)).xyz, 1.0)).xyz;
				// the screen holds what is in front of the exit point from the eye; take it only if it lies inside the box
				if (all(lessThan(abs(hit2 - off), hc + 0.05))) {
					s2 = textureLod(screen_tex, uv2, 0.0).rgb;
					L2 = min(L2, length(hit2 - p_s));
				}
			}
		}
		vec3 T2 = exp(-c * L2);
		float depth2 = max(-0.5 * rr.y * L2, 0.0);
		vec3 glow2 = top_light * exp(-water_kd * depth2) * b / max(c, vec3(1e-4)) * (1.0 - T2) * 0.25 * water_exposure;
		behind = scene_r * tt + (s2 * T2 + glow2) * (1.0 - tt);
	}
	vec3 col = (behind * T + glow) * tint * trans;
	if (show_path) col = vec3(L / 10.0);
	ALBEDO = none ? scene : col;
}
