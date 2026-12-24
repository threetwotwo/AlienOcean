// The way of a young fish from its egg (blockout_hatch.gd where_()), shared by young_rise.gdshader and the light it stirs up (young_spark.gdshader). c = (when it opened, s; two random numbers; its pace, m/s).
uniform float top_y = 0.0;             // the water's surface
uniform vec3 away = vec3(1.0, 0.0, 0.0);   // from the stone outward
uniform vec3 flow = vec3(0.0);         // m/s
uniform vec3 eye = vec3(1e6);          // hers: they part round her
vec3 way(vec3 egg, float t, vec4 c) {
	float a = 6.2832 * c.y; float r = sqrt(c.z); vec3 side = normalize(cross(away, vec3(0.0, 1.0, 0.0))); float s = 1.0 - exp(-t / 1.4);
	vec3 p = egg + away * (0.20 + 0.16 * c.z) * s + (side * cos(a) + away * sin(a)) * r * (0.10 * s + 0.012 * t) + vec3(0.0, 1.0, 0.0) * c.w * (t - 1.5 * (1.0 - exp(-t / 1.5))) + flow * t * s;
	return p + 0.018 * s * vec3(sin(1.7 * t + 40.0 * c.y), 0.5 * sin(2.3 * t + 30.0 * c.z), cos(1.9 * t + 50.0 * c.z));
}
