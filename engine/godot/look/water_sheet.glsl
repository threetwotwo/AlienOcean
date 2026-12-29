#version 450
// Water sheet 0.1.0 (thread "Make the grass react to her", 29 Dec 2026): a flat sheet of water that what swims pushes about. The push goes round the body, curls
// behind it and calms down. adapters/godot/water_sheet.gd runs the steps in order and says what they are for. After Stam, "Stable Fluids" (1999); the wrapped square is
// look/sea_touch_run.glsl's: a cell is one place in the world for good, so nothing is shifted when the sheet follows her.
// Kept in a cell: speed toward world x, speed toward world z, how fast the water is pressed down (m/s), and one amount that is carried along (the grass has none; foam can).
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D was;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image2D now;
layout(set = 0, binding = 2) uniform sampler2D press_was;
layout(set = 0, binding = 3, r32f) uniform writeonly image2D one;      // the piling up (step 1) or the pressure (step 2)
layout(set = 0, binding = 4) uniform sampler2D piled;
layout(set = 0, binding = 5, std430) readonly buffer Bodies { vec4 body[]; };    // three each: one end x z, other end x z | radius, reach beyond it, weight, amount given off a second | speed x, down, z
layout(push_constant) uniform Now { int step_; int bodies; int n; float cell; vec2 middle; float dt; float calm; float press_calm; float spread; float curl; float grip; float fade; float sharp; float p0; float p1; };

ivec2 wrap(ivec2 p) { return p & (n - 1); }
vec4 at(ivec2 p) { return texelFetch(was, wrap(p), 0); }
float pr(ivec2 p) { return texelFetch(press_was, wrap(p), 0).x; }
float spin(ivec2 p) { return 0.5 * (at(p + ivec2(1, 0)).y - at(p - ivec2(1, 0)).y - at(p + ivec2(0, 1)).x + at(p - ivec2(0, 1)).x) / cell; }

// the carried amount through 4 x 4 cells (Catmull-Rom, held within the four nearest): its edges stay crisp however long it drifts
float crisp(vec2 uv) {
	vec2 q = uv * float(n) - 0.5; ivec2 b = ivec2(floor(q)); vec2 f = fract(q); vec4 wx = vec4(f.x * (-0.5 + f.x * (1.0 - 0.5 * f.x)), 1.0 + f.x * f.x * (-2.5 + 1.5 * f.x), f.x * (0.5 + f.x * (2.0 - 1.5 * f.x)), f.x * f.x * (-0.5 + 0.5 * f.x)),
		wy = vec4(f.y * (-0.5 + f.y * (1.0 - 0.5 * f.y)), 1.0 + f.y * f.y * (-2.5 + 1.5 * f.y), f.y * (0.5 + f.y * (2.0 - 1.5 * f.y)), f.y * f.y * (-0.5 + 0.5 * f.y));
	float s = 0.0, lo = 1e9, hi = -1e9;
	for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) { float a = at(b + ivec2(i - 1, j - 1)).w; s += a * wx[i] * wy[j]; if ((i == 1 || i == 2) && (j == 1 || j == 2)) { lo = min(lo, a); hi = max(hi, a); } }
	return clamp(s, lo, hi);
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy); float L = cell * float(n);
	if (step_ == 0) {      // carried along, calmed, pushed
		vec2 x = (vec2(p) + 0.5) * cell, off = x - middle; off -= L * floor(off / L + 0.5); x = middle + off;
		vec4 v = texelFetch(was, p, 0); vec2 from = (x - v.xy * dt) / L; v = textureLod(was, from, 0.0); if (sharp > 0.5) v.w = crisp(from);
		v.xy *= exp(-dt / calm); v.z *= exp(-dt / press_calm); v.w *= exp(-dt / fade);
		for (int i = 0; i < bodies; i++) {
			vec4 e = body[3 * i], k = body[3 * i + 1], u = body[3 * i + 2]; vec2 a = e.xy, b = e.zw - e.xy, r = x - a; r -= b * clamp(dot(r, b) / max(dot(b, b), 1e-6), 0.0, 1.0);
			float s = clamp((k.x + k.y - length(r)) / max(k.y, cell), 0.0, 1.0); s *= s * (3.0 - 2.0 * s);
			if (s <= 0.0) continue;
			float g = (1.0 - exp(-dt * grip)) * s * k.z; v.xyz = mix(v.xyz, vec3(u.xz, u.y), g); v.w += k.w * s * dt;
		}
		float rim = max(abs(off.x), abs(off.y)) / L;      // it is still where the square comes round
		imageStore(now, p, v * (1.0 - smoothstep(0.40, 0.48, rim)));
	} else if (step_ == 1) {      // what comes in less what goes out. What is pressed down from above has to leave sideways: there the sheet may give water off
		float d = 0.5 * (at(p + ivec2(1, 0)).x - at(p - ivec2(1, 0)).x + at(p + ivec2(0, 1)).y - at(p - ivec2(0, 1)).y) / cell;
		imageStore(one, p, vec4(d - spread * at(p).z));
	} else if (step_ == 2) {      // one round of the pressure
		imageStore(one, p, vec4(0.25 * (pr(p + ivec2(1, 0)) + pr(p - ivec2(1, 0)) + pr(p + ivec2(0, 1)) + pr(p - ivec2(0, 1)) - cell * cell * texelFetch(piled, p, 0).x)));
	} else {      // the pressure turns the water aside; the small curls keep turning
		vec4 v = at(p); v.xy -= 0.5 * vec2(pr(p + ivec2(1, 0)) - pr(p - ivec2(1, 0)), pr(p + ivec2(0, 1)) - pr(p - ivec2(0, 1))) / cell;
		float c = spin(p); vec2 g = vec2(abs(spin(p + ivec2(1, 0))) - abs(spin(p - ivec2(1, 0))), abs(spin(p + ivec2(0, 1))) - abs(spin(p - ivec2(0, 1)))); g /= length(g) + 1e-3;
		v.xy += curl * cell * dt * c * vec2(g.y, -g.x); imageStore(now, p, v);
	}
}
