#ifndef FOAM_GRAINS_INC
#define FOAM_GRAINS_INC
// Foam that the water itself has laid out (adapters/godot/foam_grains.gd, look/foam_grains.glsl; 2 Jan 2027), drawn. Include after look/foam_near.gdshaderinc. The map knows where foam lies, how thick and how young, to about two centimetres; finer than that are only the single bubbles, by the same hand as the open sea's near foam
global uniform sampler2D grain_map : filter_linear_mipmap, repeat_disable;      // how many layers / 8, how young 0..1
global uniform vec4 grain_at;      // the middle, island x, y; its size m; 0 = there is none, 1 .. 2 = there is one, and where its bubbles are in their turn
#if !defined(WHITE_WATER) && !defined(WHITE_HOLE)
global uniform float sea_clock;      // (those two bring it with look/white_water.gdshaderinc)
#endif
global uniform sampler2D grain_ride : filter_linear, repeat_disable;      // how far the water there has come, x, y m: twice, each starting anew in its turn
float grain_in(vec2 x) { vec2 d = abs(x - grain_at.xy) / max(grain_at.z, 1.0); return grain_at.w < 0.5 ? 0.0 : 1.0 - smoothstep(0.43, 0.485, max(d.x, d.y)); }
// how much air hangs in the water there: under foam and half a metre round it the sea is a pale cloud, and what stands deeper in it is gone. (Round a rock or a ship; what air a swimmer beats in her own pool tells, touch_all)
float grain_air(vec2 x) { float w = grain_in(x) * wash_in(x); return w > 0.0 ? 0.95 * w * smoothstep(0.02, 1.1, 8.0 * textureLod(grain_map, (x - grain_at.xy) / grain_at.z + 0.5, 5.0).r) : 0.0; }
// how much of the water there wears bubbles, be it one layer: the sun's mirror breaks up in them (drawn through them it was a handful of white dots)
float grain_film(vec2 x) { float w = grain_in(x); return w > 0.0 ? w * smoothstep(0.02, 0.30, 8.0 * textureLod(grain_map, (x - grain_at.xy) / grain_at.z + 0.5, 2.3).r) : 0.0; }
float grain_core(vec2 x) { vec2 d = abs(x - wash_at.xy) / max(wash_at.z, 1.0); return grain_at.w < 0.5 || wash_at.w < 0.5 ? 0.0 : 1.0 - smoothstep(0.24, 0.42, max(d.x, d.y)); }
// x: where; fp: m a pixel covers. Gives cover 0..1, how much sky it sees 0..1, its slope x, y; more: how young, how thick 0..1, how much lies round about (layers)
// The map says how much foam lies there, softened to some six centimetres; what one sees of it is bubbles from a few millimetres to a hand, packed and opening one after the other, by the same grown tile as all near foam. (Each grain drawn as a white spot was rice on the water)
vec4 grain_foam(vec2 x, float fp, out vec3 more) {
	float rock_ = wash_in(x), t_ = grain_at.z / 2048.0, base = max(log2(max(fp, 1e-5) / t_), mix(0.9, 1.3, rock_));      // (rock_: in the white water of a rock or a ship; else it is a swimmer's, whose rafts are finer and lie thinner)
	 vec2 uv = (x - grain_at.xy) / grain_at.z + 0.5;
	vec4 g = textureLod(grain_map, uv, base); float d = 8.0 * g.r, wide = 8.0 * textureLod(grain_map, uv, base + 2.5).r; more = vec3(g.g, 1.0 - exp(-0.45 * d), wide); 
	vec2 e_ = vec2(0.14, 0.0), s_ = vec2(wash_read(x + e_).w - wash_read(x - e_).w, wash_read(x + e_.yx).w - wash_read(x - e_.yx).w) / (2.0 * e_.x); vec4 here_ = wash_read(x); float z_ = here_.w, steep = smoothstep(0.7, 1.7, length(s_)) * wash_in(x);
	d = max(d, 1.3 * steep * smoothstep(0.05, 0.25, here_.y)); more.y = 1.0 - exp(-0.45 * d); if (d < 0.01) return vec4(0.0);      // (water that falls is full of air, whatever foam it brought)
	float near_ = 1.0 - smoothstep(0.018, 0.085, fp), m = 1.0 - exp(-0.9 * d), w = clamp(6.0 * fp, 0.06, 0.5); 
	vec4 o_ = textureLod(grain_ride, uv, 0.0); float h_ = fract(grain_at.w + 0.45 * sin(1.7 * x.x + 0.6 * x.y) + 0.45 * sin(1.9 * x.y - 0.9 * x.x + 1.3)), t1 = 1.0 - abs(2.0 * h_ - 1.0), sharp = mix(1.0, 1.0 / sqrt(t1 * t1 + (1.0 - t1) * (1.0 - t1)), clamp(length(o_.xy - o_.zw) * 12.0, 0.0, 1.0)); vec2 q = (x - o_.xy) / 0.8, r = (x - o_.zw) / 0.8;      // (the finest bubbles ride on the water, two sets in turns: one alone was drawn out to brush strokes. Mixed they would be flat: sharp)
	vec4 a = 0.5 + sharp * (mix(texture(ww_skin, r), texture(ww_skin, q), t1) - 0.5), b = 0.5 + sharp * (mix(texture(ww_skin, r.yx / 2.9 + 0.37), texture(ww_skin, q.yx / 2.9 + 0.37), t1) - 0.5);
	{      // where water falls the map, which looks straight down, would draw its foam out into feathers: there the bubbles are read from the side and come down with the water
		if (steep > 0.0) {
			float fell = fract(2.4 * sea_clock / 1.6), side = smoothstep(0.35, 0.65, abs(s_.x) / max(abs(s_.x) + abs(s_.y), 1e-3)); vec2 u1 = vec2(x.y / 0.9, z_ / 1.6 + fell), u2 = vec2(x.x / 0.9, z_ / 1.6 + fell); vec2 gx = fp / vec2(0.9, 0.0), gy = fp / vec2(0.0, 1.6);
			vec4 c1 = mix(textureGrad(ww_skin, u2, vec2(gx.x, 0.0), vec2(0.0, 1.5 * gy.y)), textureGrad(ww_skin, u1, vec2(gx.x, 0.0), vec2(0.0, 1.5 * gy.y)), side), c2 = mix(textureGrad(ww_skin, 0.43 * u2 + 0.3, vec2(0.43 * gx.x, 0.0), vec2(0.0, 0.65 * gy.y)), textureGrad(ww_skin, 0.43 * u1 + 0.3, vec2(0.43 * gx.x, 0.0), vec2(0.0, 0.65 * gy.y)), side);
			a = mix(a, c1, steep); b = mix(b, c2, steep);
		}
	}
	float eye_ = (1.0 - smoothstep(0.005, 0.016, fp)) * (1.0 - steep), bub = 0.0;
	if (eye_ > 0.0) { vec2 q3 = q.yx * 0.55 + 0.71, r3 = r.yx * 0.55 + 0.71; bub = eye_ * sharp * mix(texture(ww_skin, r3).r - texture(ww_skin, r3, 3.5).r, texture(ww_skin, q3).r - texture(ww_skin, q3, 3.5).r, t1); }      // (by a swimmer's own eye, an arm's length off, one sees the single bubbles, half a centimetre to two: the same raft once more, only its bubbles)
	float new_ = mix(smoothstep(0.10, 0.80, g.g), 1.0, rock_); m = mix((1.0 - exp(-0.9 * d * mix(0.9, 1.5, smoothstep(0.45, 0.85, g.g)))) * mix(0.56, 1.0, smoothstep(0.20, 0.80, g.g)), m, rock_); w = max(w, 0.30 * (1.0 - new_));      // (a swimmer's: densest where it was beaten just now. Old foam goes to lace from within: its bubbles burst, and the rest hangs on round the holes, with soft rims)
	float rim_ = (1.0 - rock_) * (1.0 - smoothstep(0.25, 1.5, wide)); m *= 1.0 - 0.20 * rim_; w = max(w, 0.36 * rim_);      // (a swimmer's: towards its edge the foam lies thinner)
	float fine_ = 0.62 - 0.36 * rock_ * smoothstep(0.004, 0.014, fp);      // (the small bubbles of a wide apron, seen from some metres off, were grit: there the big ones tell where it opens)
	float op = clamp((fine_ * a.r + (1.0 - fine_) * b.r + 0.4 * bub - 0.5) * 1.35 + 0.5, 0.0, 1.0) - 1.0 + m * (1.0 + 2.0 * w) - w, c = smoothstep(-w, w, op) * smoothstep(0.02, 0.12, m);
	c *= mix(1.0, mix(0.50, 1.0, smoothstep(0.0, 0.40, op)), near_); c = max(c, mix(0.05, 0.30, rock_) * near_ * smoothstep(0.10, 0.55, m) * clamp(1.0 + 4.5 * bub, 0.2, 2.2));      // (at its rim a raft is one bubble thick, and between the rafts single bubbles float: cut straight from white to blue it was paper)
	c = mix(smoothstep(0.05, 0.85, m), c, near_);
	c = max(c, rim_ * smoothstep(0.02, 0.45, wide) * (0.03 + 0.42 * smoothstep(0.50, 0.80, 0.5 * (a.r + b.r))));      // (round it lies a veil of single bubbles a hand wide: white to a cut edge it was a sticker. Thinner foam is drawn weaker in touch_foam already; twice, it was blue in the evening)
	c *= mix(mix(0.34, 0.62, smoothstep(0.5, 2.2, d)), 1.0, new_);      // (and it wears thin before it goes: one sees the water through it. All white to the last it was crumbs of paper)
	float calm_ = mix(1.0, 0.40, smoothstep(0.004, 0.014, fp));      // (from some metres off the single bubbles' own light and shade is only grain)
	float e = 1.5 * max(exp2(base) * t_, fp) / grain_at.z, h0 = 1.0 - exp(-0.35 * d), hx = 1.0 - exp(-2.8 * textureLod(grain_map, uv + vec2(e, 0.0), base).r), hy = 1.0 - exp(-2.8 * textureLod(grain_map, uv + vec2(0.0, e), base).r);      // (thick foam stands some centimetres over the water)
	vec2 sl = vec2(hx - h0, hy - h0) * mix(0.13, 0.26, rock_) / (e * grain_at.z) + near_ * calm_ * (1.2 * (a.ba - 0.5) + 1.9 * (b.ab - 0.5) * smoothstep(0.2, 1.5, d));
	vec3 sun_ = water_sun_air; float lee_ = smoothstep(0.15, 2.6, 8.0 * textureLod(grain_map, uv + normalize(vec2(sun_.x, -sun_.z) + vec2(1e-5, 0.0)) * (0.10 + 1.2 * e * grain_at.z) / grain_at.z, base + 0.7).r - d);      // (behind a thicker heap it lies in the heap's own shade)
	float sky_ = clamp((1.0 - mix(0.22, 0.45, rock_) * lee_) * (mix(0.86, 0.42, rock_) + mix(0.04, 0.34, rock_) * h0 + near_ * (calm_ * (0.70 * (a.g - 0.5) + 0.95 * (b.g - 0.5)) + 1.3 * bub)), 0.06, 1.0); sky_ = mix(sky_, 1.0, 0.45 * (1.0 - sf_clear()));      // (under a closed sky light comes from all sides)
	return vec4(c, sky_, sl);
}
#endif
