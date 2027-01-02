// Spray parcels seen from the air 0.1.0 (look/spray_parcels.glsl flies them): a parcel of mist is a small soft puff that the air's eddies spread as it goes, its drops the same number, so it thins as it grows; a parcel of drops is a few sparks,
// drawn out along their way by the camera's own shutter. Lit as foam is, and mist sends the light on forward: with the sun behind it, it shines.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/sky_dome.gdshaderinc"
uniform sampler2D place : filter_nearest, repeat_disable; uniform sampler2D speed : filter_nearest, repeat_disable; uniform sampler2D under : filter_nearest, repeat_disable; varying float over_;      // over_: how far over the sea, in parts of the puff's own half width
global uniform float water_y; global uniform vec3 water_sun_air; global uniform float water_sun_lux; global uniform float water_sky_nits; global uniform vec3 water_sun_in; global uniform float water_exposure; global uniform vec4 sea_wind; global uniform float sea_clock;
uniform vec3 eye_v = vec3(0.0);      // how fast the camera goes m/s
uniform float shutter = 0.012;      // s
uniform float mist_s = 7.0;      // a puff is gone after so long (dry air on a fair day drinks it up; in a storm it only leaves by falling)
varying vec2 air_; varying flat float torn_;      // where in the wind this dot is (m, going with it), how far the wind has torn the mist here
varying flat vec4 p_;      // thickness, how long for its width, mist 0/1, how much of its grain one sees (near the lens; less as it is blown out: many old puffs over a dark hull were a marbled cloth)
varying flat vec3 light_; varying flat vec2 seed_;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest; varying float deep_; varying flat float thin_; varying flat vec3 to_sun_;      // toward the sun, in the puff's own frame      // m before the lens
uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;
const float KIND[3] = float[](1.0, 0.42, 0.20);      // off a ship or a wave, an animal, a swimmer (look/spray_parcels.glsl)
void vertex() {
	ivec2 at = ivec2(UV * 256.0); vec4 a = texelFetch(place, at, 0), b = texelFetch(speed, at, 0); vec2 c = VERTEX.xy; UV = c; POSITION = vec4(0.0, 0.0, -2.0, 1.0);
	int kd = clamp(int(abs(b.w) / 50.0), 0, 2); float sz = KIND[kd]; b.w -= sign(b.w) * 50.0 * float(kd); a.w /= sqrt(sz);      // (small water lives by a faster clock)
	if (a.w >= 0.0) {      // near_: close to the lens one parcel stands for a wide thin veil. As small thick puffs they hung there one by one, tufts of cotton over the water
		vec3 w = vec3(a.x, a.z + water_y, -a.y), v = vec3(b.x, b.z, -b.y) - eye_v, eye = (VIEW_MATRIX * vec4(w, 1.0)).xyz, ev = mat3(VIEW_MATRIX) * v; float dist = -eye.z;
		if (dist > 0.4) {
			float lump = b.w > 10.0 ? 1.0 : 0.0, mist = b.w < 0.0 || lump > 0.5 ? 1.0 : 0.0, px = 2.0 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), far_ = pow(max(dist / 30.0, 1.0), 0.32), near_ = kd > 0 ? 1.5 : mix(2.2, 1.0, smoothstep(18.0, 50.0, dist)), real = lump > 0.5 ? 0.22 + 1.10 * a.w : mist > 0.5 ? near_ * far_ * (b.w > -0.6 ? 0.34 + 1.20 * pow(a.w, 0.9) : 0.20 + 0.60 * pow(a.w, 0.9)) : 0.003 + 0.0014 * b.w + 0.034 * max(b.w - 8.05, 0.0); real *= mist > 0.5 ? sz : sqrt(sz); float wisp_ = mist > 0.5 && lump < 0.5 && b.w > -0.6 && kd == 0 ? 1.0 : 0.0; real *= 1.0 + 0.35 * wisp_; float r = max(real, 0.75 * px);      // (wisp_: the breath off a crest. 1 Jan 2027: round puffs one by one before the crest were grey balls; a gale draws them out into wisps, thin and some metres long)
			
			float much = mist > 0.5 ? (b.w > -0.6 ? 0.058 : 0.046) * far_ * far_ / (real * real / (sz * sz) + 0.045) : (0.10 + 0.55 * fract(float(at.x) * 0.618 + float(at.y) * 0.377)) * mix(1.0, 0.35, smoothstep(0.5, 1.8, a.w)); if (lump > 0.5) much = 0.42 / (1.0 + 2.5 * a.w) * smoothstep(1.3, 0.5, a.w); if (kd > 0) much *= kd == 1 ? 0.8 : 0.5; much *= (real * real) / (r * r); much *= smoothstep(0.0, mist > 0.5 && lump < 0.5 ? 0.30 : 0.06, a.w) * smoothstep(mist > 0.5 ? 5.0 * sz : 1.5 * sqrt(sz), mist > 0.5 ? 60.0 * sz : 6.0 * sqrt(sz), dist) * (mist > 0.5 ? smoothstep(mist_s, 0.3 * mist_s, a.w) : 1.0);      // (never thinner than a pixel: what is smaller is drawn that much fainter)
			vec3 L_ = normalize(water_sun_air); vec2 way = ev.xy - eye.xy / eye.z * ev.z; float run = lump > 0.5 ? min(length(way) * 0.07, 1.3) * sz : length(way) * shutter * (mist > 0.5 ? 1.5 : b.w > 8.05 ? 0.7 + 0.9 * fract(float(at.x) * 0.377 + float(at.y) * 0.618) : 0.22) + mist * (0.55 + 1.5 * wisp_ * smoothstep(0.1, 0.8, a.w) * smoothstep(8.0, 20.0, sea_wind.z)) * r;      // (a drop's streak is short and runs out at both ends: long ones with blunt ends were scratches on the sky)
			 vec2 d = run > 1e-4 ? normalize(way) : vec2(1.0, 0.0); float len = r + run;
			p_ = vec4(much * (1.0 - 0.35 * wisp_) * mix(1.0, r / len, 0.7), len / r, mist + lump, mist * smoothstep(1.2, 6.0, r / px) * mix(1.0, 0.4, smoothstep(0.5, 2.5, a.w))); seed_ = vec2(at) * 0.618;
			thin_ = 1.8 * sz; { vec3 l_ = mat3(VIEW_MATRIX) * L_; to_sun_ = vec3(dot(l_.xy, d), dot(l_.xy, vec2(-d.y, d.x)), l_.z); } eye.xy += d * c.x * len + vec2(-d.y, d.x) * c.y * r; POSITION = PROJECTION_MATRIX * vec4(eye, 1.0); deep_ = dist;
			{ vec3 q = (INV_VIEW_MATRIX * vec4(eye, 1.0)).xyz; vec4 s_ = texelFetch(under, at, 0); over_ = (q.y - water_y - s_.x - dot(s_.yz, vec2(q.x - w.x, w.z - q.z))) / clamp(0.7 * r, 0.12, 1.4); }      // (1 Jan 2027: the sea cut every puff that lay on it with a straight edge: rows of little grey blocks before each crest)
		 torn_ = lump > 0.5 || mist < 0.5 || kd > 0 ? 0.0 : max(smoothstep(0.15, 1.4, a.w), 0.6 * wisp_) * smoothstep(4.0, 14.0, sea_wind.z);
			{ vec3 at_ = (INV_VIEW_MATRIX * vec4(eye, 1.0)).xyz; vec2 wd = normalize(sea_wind.xy + vec2(1e-6, 0.0)); air_ = vec2(dot(vec2(at_.x, -at_.z), wd) - 0.75 * sea_wind.z * sea_clock, at_.y - water_y + 0.6 * dot(vec2(at_.x, -at_.z), vec2(-wd.y, wd.x))); }
			vec3 L = normalize(water_sun_air), V = normalize(w - CAMERA_POSITION_WORLD); float cs = dot(V, L), hg = 0.36 / pow(1.64 - 1.6 * cs, 1.5);      // (g .8, over what an even one gives)
			vec3 sky = PI * (0.4 * sky_dome_nits(vec3(0.0, 1.0, 0.0)) + 0.3 * sky_dome_nits(normalize(vec3(V.x, 0.6, V.z))) + 0.3 * sky_dome_nits(normalize(vec3(-V.x, 0.6, -V.z))));
			float beam_ = water_sun_lux * max(L.y, 0.0), clear_ = smoothstep(0.08, 0.45, beam_ / max(beam_ + PI * water_sky_nits, 1e-3));      // (as sf_clear in look/sea_foam_shade: under a closed sky mist is white; with the sun's cream it was brown smoke along the hull)
			if (mist > 0.5 && lump < 0.5 && b.w > -0.6) p_.x *= 1.75 * exp(-1.0 * a.w);      // (white and thick where it leaves the lip, thinner with every metre: its bigger drops fall out. Kept whole it hung behind each crest like cotton wool)
			if (kd == 1 && mist > 0.5 && lump < 0.5) p_.x *= exp(-0.45 * a.w);      // (what a rock throws up is thick where it struck and torn to nothing down the wind: kept whole it lay beside the rock as a slab of fog)
			if (mist > 0.5 && lump < 0.5) p_.x *= mix(1.0, (b.w > -0.6 ? 0.45 : 0.8) * exp(-(kd == 1 ? 1.5 : 0.55) * a.w), clear_);      // (in sun and dry air a cloud of drops is gone in some seconds. Kept as long as in a storm it stood behind the ship like a ball of cotton)
			vec3 sun_ = mix(vec3(1.0, 0.95, 0.85), water_sun_in, 0.6); sun_ = mix(vec3(dot(sun_, vec3(0.2126, 0.7152, 0.0722))), sun_, kd == 1 ? 0.35 * clear_ : clear_);      // (through a closed sky no yellow comes: thin mist over dark water was brown)
			light_ = (step(0.0, L.y) * water_sun_lux * sun_ * (0.30 * mix(1.0, min(hg, 6.0), clear_) + 0.42) + sky_on_white_at(sky / PI, mix(0.55, 0.9, clear_), 0.35) * PI * 1.05 * mix(1.0, 2.0, (1.0 - clear_) * smoothstep(14.0, 24.0, sea_wind.z))) * mix(vec3(1.90, 2.06, 2.19), mist > 0.5 && lump < 0.5 && b.w > -0.6 ? vec3(1.20, 1.40, 1.50) : kd == 1 ? vec3(1.34, 1.42, 1.45) : vec3(1.40, 1.36, 1.27), clear_) / PI;      // (kind 1, what a rock throws up: small puffs before dark blue water looked brown in the ship spray's cream. Under a closed sky the light the foam gets, SF_STORM_SKY, and as much of the sky's own blue as the foam keeps: the picture is balanced to that light, and what is truly grey in it looks brown. Every drop sends on all colours alike: under a blue sky mist is white with a cool shade, not blue. The thin breath off the crests cooler: as cream it was a brown smudge on the blue water)
			if (kd == 1 && mist > 0.5) light_ *= mix(vec3(1.0), vec3(1.14, 1.27, 1.40), clear_);      // (2 Jan 2027: a burst off a rock on a fair day is as white as the foam under it; thin and cream over the blue it was brown smoke)
		}
	}
}
void fragment() {
	vec2 c = UV; float l = p_.y, x = p_.z > 0.5 && p_.z < 1.5 ? abs(c.x) : max(abs(c.x) * l - (l - 1.0), 0.0), r2 = x * x + c.y * c.y; if (r2 > 1.0) discard;
	float s = 1.0 - r2, g = 1.0; if (p_.w > 0.0) { float n = 0.65 * texture(grain, seed_ + vec2(c.x * l, c.y) * 0.13, 1.6).r + 0.35 * texture(grain, seed_.yx + vec2(c.y, c.x * l) * 0.34, 1.0).r; n = smoothstep(0.2, 0.8, n); s = mix(s, max(1.0 - r2 * (1.0 + 4.6 * (1.0 - n)), 0.0), 0.6 * p_.w); g = mix(1.0, 0.7 + 1.1 * n, 0.6 * p_.w); }      // (the tile's coarse levels alone: mist has no edges. Drawn sharp, a puff by the eye was a slice of agate with rings in it. Its rim wears away first)
	if (p_.z < 0.5) g *= 1.0 - c.x * c.x;
	if (torn_ > 0.0) {      // 30 Dec: a gust tears a cloud of drops into threads and rags, and every puff that floats in it is thick or thin TOGETHER with its neighbours. With a grain of its own each, hundreds over one another came out even: a ball of smoke stood beside the ship
		float n = 0.60 * texture(grain, air_ / vec2(96.0, 34.0), 1.0).r + 0.40 * texture(grain, air_ / vec2(38.0, 13.0) + 0.37, 1.0).r; g *= mix(1.0, 1.45 * smoothstep(0.36, 0.66, n), 0.85 * torn_);
	}
	if (p_.z > 1.5) {      // (a lump of thrown water: strings and drops close together, soft where they are too fine to see, thick in front, thinning out behind. As one white body each was a piece of popcorn)
		vec2 q = vec2(c.x * l * 0.45, c.y); float y = c.y / (0.30 + 0.70 * smoothstep(-1.0, 0.6, c.x)), in_ = max(1.0 - y * y, 0.0) * smoothstep(-1.0, 0.5, c.x) * smoothstep(1.0, 0.3, c.x);
		float n = 0.5 * texture(grain, seed_ + q * 0.11, 1.0).r + 0.5 * texture(grain, seed_.yx + q.yx * 0.33, 0.5).r; s = sqrt(in_ * smoothstep(0.30, 0.75, n + 0.35 * in_ - 0.1) + 1e-6);
	}
	if (p_.z > 0.5) { float d = textureLod(depth_tex, SCREEN_UV, 0.0).r; if (d > 1e-7) { vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0); g *= smoothstep(0.0, thin_, -q.z / q.w - deep_); } g *= smoothstep(0.0, 1.0, over_); }      // (a puff that touches a hull goes over into it: cut by the deck it lay there as a row of slivers)
	ALPHA = clamp(p_.x * s * s * g, 0.0, 0.95); ALBEDO = light_ * water_exposure * (p_.z > 0.5 ? 0.80 + 0.30 * dot(vec3(c, sqrt(max(1.0 - r2, 0.0))), to_sun_) : 1.0);      // (each puff has a sunny and a shaded side: many together are a cloud with form, not a flat white patch)
}
