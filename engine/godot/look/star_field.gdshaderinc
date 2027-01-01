// The body of look/star_field.gdshader (the stars in the sky) and look/star_below.gdshader (the same stars seen through the waves).
#include "res://look/sky_map.gdshaderinc"
uniform mat3 turn;                  // the sky's own axes to the world's, now
uniform float lift = 1.0;           // what the night's finish takes off the sky, given back
uniform float gain = 1.0;
uniform float size = 1.0;            // of a star's point and arms
uniform float colour = 1.0;
uniform float twinkle = 1.0;
uniform float faint = 1.0;          // share of the small stars: a moonlit sky drowns them
uniform float drowned = 0.0;        // stars weaker than this are lost in the light of dusk
uniform vec4 moon_a;                // direction, radius (rad)
uniform vec4 moon_b;
uniform vec4 fall;                  // the falling star: when it starts (s), three numbers of chance
global uniform float sky_time;
uniform sampler2D list : filter_nearest, hint_default_black;      // tools/sky/grow_stars.py: direction (octahedral), light, colour
varying vec3 light_;
varying flat vec3 hue_;             // a star is white in its middle and shows its colour in the glow round it
varying flat vec4 what;             // kind, the core's width (px), the points' light, their length (px)
varying flat vec2 more;             // a leader's shape, how far its colours part now
varying vec2 at_;
float wave(float t, float s) { return 0.5 * sin(t + s) + 0.3 * sin(t * 1.73 + s * 5.1) + 0.2 * sin(t * 2.91 + s * 9.7); }
float bit(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float puff(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(bit(i), bit(i + vec2(1.0, 0.0)), f.x), mix(bit(i + vec2(0.0, 1.0)), bit(i + 1.0), f.x), f.y); }      // pockets of air
uniform float melt = 0.0;           // 1 = close round a moon the stars drown in its light (look/sky.gdshader, moon_in_air), 0 = only behind its face
float past(vec3 d, vec4 m) { return smoothstep(m.w * mix(1.0, 1.05, melt), m.w * mix(1.12, 2.1, melt) + 0.002, acos(clamp(dot(d, normalize(m.xyz + 1e-6)), -1.0, 1.0))); }
float near(vec3 d, vec4 m) { if (m.w <= 0.0) return 0.0; float a = acos(clamp(dot(d, normalize(m.xyz + 1e-6)), -1.0, 1.0)); return exp(-a / 0.16); }      // how much of a moon's glow lies here
#ifdef STARS_BELOW
global uniform sampler2DArray sea_disp : filter_linear_mipmap, repeat_enable;
global uniform vec4 sea_patch;
global uniform float water_y;
uniform float held = 1.0;           // seen from below: how many times darker this mood's sea is drawn than the one the stars were set in; their own light stays what it was (world_root)
uniform float below = 0.8;          // how many times brighter than the sky round it a star of light 1 stands
uniform float calm = 0.55;          // share of the smallest ripples' bend that is shown: all of it scatters a star over the whole window
const float RIPPLE = 0.12;          // m between two reads of the waves' height
float high(vec2 x) { float h = 0.0; for (int c = 0; c < 4; c++) { float l = sea_patch[c]; h += textureLod(sea_disp, vec3(x / l, float(c)), max(log2(RIPPLE * 256.0 / l), 0.0)).z; } return h; }      // (island metres: y = -z, as look/sea_waves.gdshaderinc)
// where a star at d stands for an eye so deep under the waves, and how the waves gather its light (1 = as through still water); beside = m to the next slope of the waves that shows it too
vec3 through_waves(vec3 d, vec3 eye, float deep, vec2 beside, out float gather) {
	vec3 u = vec3(d.x, 0.0, d.z) / 1.333; u.y = sqrt(max(1.0 - dot(u, u), 0.0)); gather = 1.0;
	for (int i = 0; i < 2; i++) {
		vec2 x = vec2(eye.x + u.x * deep / u.y, -(eye.z + u.z * deep / u.y)) + beside; float m = high(x), a = high(x + vec2(RIPPLE, 0.0)), b = high(x - vec2(RIPPLE, 0.0)), c = high(x + vec2(0.0, RIPPLE)), e = high(x - vec2(0.0, RIPPLE));
		vec2 g = calm * vec2(a - b, c - e) / (2.0 * RIPPLE); vec3 n = normalize(vec3(-g.x, 1.0, g.y)); float ca = max(dot(d, n), 0.0), cw = sqrt(1.0 - (1.0 - ca * ca) / 1.7769);
		u = normalize(d + (1.333 * cw - ca) * n); float q = 1.0 + 0.125 * calm * min(deep, 5.0) * (a + b + c + e - 4.0 * m) / (RIPPLE * RIPPLE); gather = clamp(1.0 / max(q * q, 0.05), 0.15, 3.0);
	}
	return u;
}
#endif
void vertex() {
	int id = VERTEX_ID / 6, at = VERTEX_ID % 6, wide = textureSize(list, 0).x; bool falls = id >= wide * textureSize(list, 0).y;
	vec2 corner = vec2(at == 1 || at == 2 || at == 4 ? 1.0 : -1.0, at == 2 || at == 4 || at == 5 ? 1.0 : -1.0);
	vec4 star = falls ? vec4(0.0, 0.0, 1.0, 0.0) : texelFetch(list, ivec2(id % wide, id / wide), 0);
#ifdef STARS_BELOW
	float shard = star.z < 0.0 ? 1.0 : 0.0; star.z = abs(star.z);
#endif
	vec3 o = vec3(star.xy, 1.0 - abs(star.x) - abs(star.y)); if (o.z < 0.0) o.xy = (1.0 - abs(o.yx)) * vec2(o.x >= 0.0 ? 1.0 : -1.0, o.y >= 0.0 ? 1.0 : -1.0);
	vec3 d = normalize(turn * normalize(o)), own = vec3(mod(star.w, 256.0), mod(floor(star.w / 256.0), 256.0), floor(star.w / 65536.0)) / 255.0 * 1.6; float kind = falls ? 2.0 : 0.0, luck = fract(float(id) * 0.61803399);
	float y = star.z, k = VIEWPORT_SIZE.y / 1080.0 * size;
	mat3 to_view = mat3(VIEW_MATRIX);
	float el = max(d.y, 0.0), air = 1.0 / (el + 0.025 * exp(-11.0 * el)), through = exp(-0.13 * (air - 1.0)) * smoothstep(0.0, 0.05, d.y);
	vec3 dim = exp(-vec3(0.02, 0.06, 0.16) * min(air - 1.0, 14.0));      // low stars are warmer
	float free = min(past(d, moon_a), past(d, moon_b)) * sky_clouds(d).a;
	vec4 p = PROJECTION_MATRIX * vec4(to_view * d, 0.0); float px = 0.0; at_ = corner;
	if (kind < 0.5) {
		// 0.3.0 (29 Dec; Gary: "can we add layers/complexity. colors. twinkle sequence. twinkle shapes. how do stars twinkle - i think because of the atmosphere yes?"). FOUR LAYERS by light alone: dust that hardly stirs, small stars that
		// flicker softly, bright ones in clear colours, and a few leaders with points of their own shape. All twinkle because pockets of warm and cold air bend their light, and the wind carries the pockets on: the twinkling travels over the sky from
		// star to star. Low stars shine through ten times the air: quicker, and red, green and blue apart; high ones are nearly calm
		float low = smoothstep(1.2, 5.0, air), s = luck * 91.7, t = sky_time * mix(2.4 + 2.2 * luck, 4.5 + 3.5 * luck, low);
		vec2 lie = d.xz / (d.y + 0.18); float pocket = smoothstep(0.42, 0.78, puff(lie * 2.3 - vec2(0.21, 0.13) * sky_time));
		// POINTED, as the Unreal night had it (sun_v184.py M_Stars, v27 to v87; Gary on it: "stars are back with glints! i want it this style, keep it", and on 29 Dec: "instead of a radial blur we used a pointed star"):
		// a sharp point with short arms, no round glow. Near a moon they drown in its light (Gary, v42: "stars should be more dim closer to the moon")
		y *= mix(faint, 1.0, smoothstep(0.25, 0.9, y)) * (drowned > 0.0 ? smoothstep(0.7 * drowned, 1.8 * drowned, y) : 1.0);
		float veil = near(d, moon_a) + near(d, moon_b); y *= y / (y + 2.2 * veil + 1e-4);
		float g = clamp(log2(max(y / 0.7, 1.0)) / 3.6, 0.0, 1.0), lead = smoothstep(3.6, 4.6, y);
		// a bright star's own sequence: long calm, a quick flicker as a pocket's edge comes over it, one flash in which its points shoot out and its colours part, calm again
		float ph = fract(sky_time / mix(6.5, 10.0, fract(luck * 7.31)) - dot(lie, vec2(0.30, 0.19)) + 0.35 * luck), rush = smoothstep(0.50, 0.60, ph) * (1.0 - smoothstep(0.76, 0.80, ph)), burst = smoothstep(0.785, 0.815, ph) * pow(1.0 - smoothstep(0.80, 0.97, ph), 1.5);
		float big = step(0.01, g) * twinkle; rush *= big; burst *= big;
		float deep = twinkle * mix(mix(0.06, 0.34, pocket) * smoothstep(0.05, 0.40, y), mix(0.10, 0.20, low), step(0.01, g)) * mix(1.0, 2.2, low), quick = 1.5 * rush * wave(sky_time * (11.0 + 4.0 * luck), s + 5.0);      // (its own clock: a clock that speeds up jumps)
		float apart = max(low, 0.5 * rush); vec3 tw = exp(deep * vec3(wave(t, s), wave(t - 0.75 * apart, s), wave(t - 1.5 * apart, s)) - 0.12 * deep * deep + quick * vec3(1.05, 0.95, 0.80));      // (the air's lens flashes more than it fades: the logarithm swings evenly, as measured in real starlight)
		float core = mix(0.62, 1.15, g) * k; core = max(core, 0.6); float arm = mix(2.5, 13.0, g * g) * k * (0.80 + 0.55 * quick + 0.75 * burst); px = max(4.0 * core, arm * 1.25 + 1.0);
		vec3 own_ = mix(vec3(1.0), own, clamp(colour * mix(0.8, 1.8, smoothstep(0.0, 0.30, g)), 0.0, 1.9)); hue_ = max(own_, vec3(0.05)); light_ = dim * tw * min(y, 1.2 + 0.35 * y) * through * free * mix(1.0, 0.78 + 0.75 * burst, step(0.01, g));
		float form = lead > 0.5 ? 1.0 + floor(fract(luck * 23.17) * 2.999) : 0.0;      // a leader: 1 four long points, 2 four long and four short between, 3 tall and thin
		what = vec4(0.0, core, pow(g, 0.8) * clamp(0.62 + 0.60 * quick + 0.55 * burst, 0.05, 1.2), max(arm, 1.5)); more = vec2(form, burst * smoothstep(0.1, 0.5, g)); at_ = corner * px;
		p.xy += corner * px * 2.0 / VIEWPORT_SIZE * p.w;
	} else {                       // the falling star: a thin bright streak, a second long
		float t = (sky_time - fall.x) / 0.9; float az = fall.y * 6.2831853, h = mix(0.35, 0.75, fall.z); vec3 a = normalize(vec3(cos(az), h, sin(az)));
		vec3 side = normalize(cross(a, vec3(0, 1, 0))); vec3 way = normalize(side * (fall.w > 0.5 ? 1.0 : -1.0) - vec3(0, 0.55 + 0.4 * fall.w, 0));
		vec3 head = normalize(a + way * 0.24 * t), tail = normalize(a + way * max(0.24 * t - 0.075 * smoothstep(0.0, 0.3, t), 0.0));
		p = PROJECTION_MATRIX * vec4(to_view * head, 0.0); vec4 q = PROJECTION_MATRIX * vec4(to_view * tail, 0.0);
		bool on = t > 0.0 && t < 1.0 && min(p.w, q.w) > 0.02; vec2 dir = normalize((p.xy / p.w - q.xy / q.w) * VIEWPORT_SIZE + 1e-5);
		vec4 o = corner.x < 0.0 ? q : p; o.xy += vec2(-dir.y, dir.x) * corner.y * 2.6 * k * 2.0 / VIEWPORT_SIZE * o.w; p = o;
		light_ = on ? vec3(0.85, 0.95, 1.15) * 3.2 * sin(3.14159 * t) * through * sky_clouds(head).a : vec3(0.0); what = vec4(2.0, 0.3, 0.0, 0.0);
	}
	light_ *= gain * lift;
#ifdef STARS_BELOW
	// Their light comes through the surface exactly where the sky's does, so a star is written as HOW MANY TIMES brighter than the sky just there (blend_mul): it takes the water's own blue, and goes out where a wave shows the dark
	// (Gary, 29 Dec, on white pointed ones added on top: "Are the stars too white/bright? Looks like they are underwater"). No points: a wave smears a star along its slope
	float deep = max(water_y - CAMERA_POSITION_WORLD.y, 0.02), gather = 1.0; vec3 u = kind < 0.5 && y > 0.0 && d.y > 0.02 ? through_waves(d, CAMERA_POSITION_WORLD, deep, shard * (0.18 + 0.03 * deep) * vec2(cos(luck * 6.2832), sin(luck * 6.2832)), gather) : vec3(0.0, 1.0, 0.0);
	vec3 still = vec3(d.x, 0.0, d.z) / 1.333; still.y = sqrt(max(1.0 - dot(still, still), 0.01)); float way = deep / max(u.y, 0.1); p = PROJECTION_MATRIX * vec4(to_view * (u * way * 0.93), 1.0); vec4 p0 = PROJECTION_MATRIX * vec4(to_view * (still * way * 0.93), 1.0);
	vec2 off = (p.xy / max(p.w, 1e-3) - p0.xy / max(p0.w, 1e-3)) * 0.5 * VIEWPORT_SIZE; float far_ = length(off); vec2 along = far_ > 0.01 ? off / far_ : vec2(1.0, 0.0);
	float thin = (1.25 + 0.95 * smoothstep(0.7, 6.0, star.z)) * k * (1.0 + deep / 25.0), long_ = thin + min(0.08 * far_, 0.9 * k); what = vec4(0.0, thin, long_, 0.0); at_ = corner * 3.0 * long_;
	light_ *= kind < 0.5 && d.y > 0.02 ? below * mix(0.05, 1.0, smoothstep(0.6, 3.0, star.z)) * smoothstep(0.68, 0.80, u.y) * gather * thin / long_ * exp(-deep / 10.0) : 0.0; light_ = held * 3.6 * light_ / (light_ + 3.6);
	light_ *= mix(1.0, 0.75 * smoothstep(0.7, 1.7, gather), shard);
	p.xy += (along * at_.x + vec2(-along.y, along.x) * at_.y) * 2.0 / VIEWPORT_SIZE * p.w; POSITION = p.w <= 0.0 || y <= 0.0 || light_.g < 0.03 ? vec4(2.0, 2.0, 2.0, -1.0) : p;
#else
	bool off = p.w <= 0.0 || y <= 0.0 || d.y < -0.02 || max(light_.r, light_.b) < 1e-5; p.z = 0.0;      // (the far end of a reversed depth)
	POSITION = off ? vec4(2.0, 2.0, 2.0, -1.0) : p;
#endif
}
void fragment() {
#ifdef STARS_BELOW
	vec2 q = at_ / vec2(what.z, what.y); ALBEDO = vec3(1.0) + light_ * mix(hue_, vec3(1.0), 0.5) * max(exp(-0.5 * dot(q, q)) - 0.011, 0.0);
#else
	vec2 q = at_; float r2 = dot(q, q), a = 0.0; vec3 tint = vec3(1.0);
	if (what.x < 0.5) {
		float core = exp(-0.5 * r2 / (what.y * what.y)); a = core; tint = mix(hue_, vec3(1.0), 0.22 * core);
		if (what.z > 0.0) {
			vec2 w = abs(q), long_ = what.w * (more.x > 2.5 ? vec2(0.50, 1.22) : vec2(1.0)); float th = 0.42 * what.y * what.y; vec2 l = pow(max(1.0 - w / long_, 0.0), vec2(2.0));
			float arms = max(exp(-w.y * w.y / th) * l.x, exp(-w.x * w.x / th) * l.y);
			if (more.x > 1.5 && more.x < 2.5) { vec2 x = abs(vec2(q.x + q.y, q.x - q.y)) * 0.70711, m = pow(max(1.0 - x / (what.w * 0.46), 0.0), vec2(2.0)); arms = max(arms, 0.75 * max(exp(-x.y * x.y / th) * m.x, exp(-x.x * x.x / th) * m.y)); }
			a += 0.85 * what.z * (1.0 - core) * arms;
			float out_ = clamp(sqrt(r2) / max(what.w, 1.0), 0.0, 1.0); tint = mix(tint, clamp(vec3(1.5 - abs(out_ - 0.85) * 3.2, 1.35 - abs(out_ - 0.5) * 3.2, 1.5 - abs(out_ - 0.2) * 3.0), 0.25, 1.4), 0.55 * more.y * (1.0 - core));      // in the flash an arm runs from blue to red, as light parted by the air
		}
	} else { float l = 0.5 + 0.5 * q.x; a = exp(-q.y * q.y / (0.09 * (0.25 + 0.75 * l))) * l * l * smoothstep(1.0, 0.96, l); }
	ALBEDO = light_ * tint * a; ALPHA = 0.0;
#endif
}
