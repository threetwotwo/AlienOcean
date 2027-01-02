#ifndef SCHOOL_SHADE
#define SCHOOL_SHADE
// The shade of a school of thousands 0.1.0 (thread "Fill the sea with huge fish schools", 2 Jan 2027; Gary on the first wall: "Seems like an unlit stage. There's a certain flatness"). Six thousand fish stood each in the
// light of empty water: as bright in the heart of the school as at its rim, and the water between them too. A real one drinks the light: bright at its upper edge, dark inside. The graphics chip counts how
// much fish there is in every three quarters of a metre (fish/school_shade.glsl) and how much of the sun and of the sky comes past it; here every lit thing (SUN_ATT, w_fill_here, CREATURE_PLACE) and the
// water itself (place_glow) asks for its place. One school at a time, the last to enter the sea. Off (school_at.w 0) = 1, and nothing is read.
global uniform sampler3D school_tex : filter_linear, repeat_disable;      // what is left of the light at a place: r the sun, g from above, b from the sides, a from below
global uniform vec4 school_at;      // the box's lowest corner, 1 = on
global uniform vec4 school_size;      // its size, m
global uniform vec4 school_sun;      // toward the sun under water
vec4 school_left(vec3 p) {
	if (school_at.w < 0.5) return vec4(1.0);
	vec3 q = (p - school_at.xyz) / school_size.xyz, c = clamp(q, 0.0, 1.0); vec4 s = textureLod(school_tex, c, 0.0);
	if (q == c) return s;
	s.gba = mix(s.gba, vec3(1.0), smoothstep(0.0, 0.6, length((q - c) * school_size.xyz) / max(school_size.x, school_size.z)));
	vec3 w = school_sun.xyz / school_size.xyz; w = mix(vec3(1e-5), w, step(vec3(1e-5), abs(w))); vec3 a = -q / w, b = (1.0 - q) / w, lo = min(a, b), hi = max(a, b);      // (under the school: where the beam that comes here left it)
	float in_ = max(lo.x, max(lo.y, lo.z)), out_ = min(hi.x, min(hi.y, hi.z)); s.r = in_ >= 0.0 && in_ < out_ ? textureLod(school_tex, q + w * (in_ + 1e-4), 0.0).r : 1.0;
	return s;
}
// What the fish take away is the light that came straight; the water between them goes on glowing, and it glows blue. So a shade in the school is deep blue, not grey: s = what is left, to a colour. DEFAULT, held beside Gary's trevally photo
const vec3 SCHOOL_BLUE = vec3(0.05, 0.17, 0.32);
vec3 school_hue(float s) { return s + (1.0 - s) * SCHOOL_BLUE; }
float school_sky(vec4 s, float y) { return mix(s.b, y > 0.0 ? s.g : s.a, y * y); }      // on a face that looks up by y
float school_water(vec3 p) { vec4 s = school_left(p); return 0.5 * s.r + 0.25 * s.g + 0.2 * s.b + 0.05 * s.a; }      // DEFAULT: what lights the water at a place
// the water along a ray, as place_glow asks for it: j 0 to 1, c what a metre takes
float school_haze(vec3 from_, vec3 d, float L, float c, float j) {
	if (school_at.w < 0.5) return 1.0;
	float sum = 0.0, T = 1.0 - exp(-c * min(L, 80.0)); for (int i = 0; i < 6; i++) sum += school_water(from_ - d * log(1.0 - (float(i) + j) / 6.0 * T) / c); return sum / 6.0;
}
#endif
