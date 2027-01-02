// a sea rock for tools/storm_lab.gd THING=rock: stone in sun and sky, dark and shining where the sea has wetted it (body_surface belongs under water)
shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/rock_sheet.gdshaderinc"
global uniform vec3 water_sun_air; global uniform float water_sun_lux; global uniform float water_exposure;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D orm : filter_linear_mipmap; uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform float wet_y = 0.0; varying vec3 n_; varying vec3 t_; varying vec3 b_; varying vec3 w_; varying vec3 o_;
void vertex() { o_ = VERTEX; n_ = mat3(MODEL_MATRIX) * NORMAL; t_ = mat3(MODEL_MATRIX) * TANGENT; b_ = mat3(MODEL_MATRIX) * BINORMAL; w_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { if (o_.y < 0.10 && length(o_.xz) > 1.22) discard;      // (the crumbs that lie round its foot on the sand)
 vec3 q = texture(bumps, UV).xyz * 2.0 - 1.0; q.z = sqrt(max(1.0 - dot(q.xy, q.xy), 0.0)); vec3 n = normalize(normalize(t_) * q.x + normalize(b_) * q.y + normalize(n_) * q.z), L = normalize(water_sun_air), a = abs(normalize(n_)); a = a * a * a; a /= a.x + a.y + a.z;
	vec3 c = texture(stone, w_.yz * 0.35).rgb * a.x + texture(stone, w_.xz * 0.35).rgb * a.y + texture(stone, w_.xy * 0.35).rgb * a.z; float ao = texture(orm, UV).r, wet = smoothstep(0.35, -0.10, w_.y - wet_y + 0.35 * (dot(c, vec3(0.333)) - 0.4)); vec3 sheet = rock_sheet(w_, normalize(n_)); wet = max(wet, sheet.y); c *= mix(vec3(0.62), vec3(0.26, 0.25, 0.24), wet);
	vec3 v = normalize(CAMERA_POSITION_WORLD - w_), sky = sky_dome_nits(normalize(n + vec3(0.0, 0.8, 0.0))), r = reflect(-v, n); r.y = abs(r.y); float f = wet * (0.03 + 0.30 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0));
	c = mix(c, vec3(0.86, 0.89, 0.90), sheet.x); ao = mix(ao, 1.0, 0.7 * sheet.x); f *= 1.0 - sheet.x; n = normalize(mix(n, normalize(n_), 0.7 * sheet.x));
	ALBEDO = (c * (vec3(1.0, 0.96, 0.88) * water_sun_lux * max(dot(n, L), 0.0) / PI + ao * sky * (0.55 + 0.45 * n.y)) + f * sky_dome_nits(normalize(r)) * ao) * water_exposure; }
