shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, blend_mix;
// Ground broken by a blow: dark cracks that glow at the bottom, then cool.
uniform vec4 tint : source_color = vec4(1.0);
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float open = 1.0;
uniform float seed = 0.0;
// 0 a star of cracks, 1 one long furrow along the blow.
uniform float furrow = 0.0;
float hash(float n) { return fract(sin(n * 91.7 + seed) * 43758.5); }
// Straight pieces with corners, the way stone splits.
float jag(float r, float n) {
	float k = r * 7.0 + hash(n) * 3.0;
	float i = floor(k);
	return mix(hash(i + n * 13.0), hash(i + 1.0 + n * 13.0), fract(k)) - 0.5;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.x, -p.y);
	const float ARMS = 13.0;
	float near = 9.0;
	for (float n = 0.0; n < ARMS; n += 1.0) {
		float dir = (n + (hash(n) - 0.5) * 0.8) / ARMS * 6.28318;
		float len = (0.35 + 0.62 * hash(n + 20.0) * hash(n + 31.0) + 0.1) * open;
		float off = abs(mod(a - dir + 9.42477, 6.28318) - 3.14159) * r;
		off = abs(mod(a - dir + 9.42477, 6.28318) - 3.14159 + jag(r, n) * 0.55 * min(r * 3.0, 1.0)) * r;
		float w = 0.030 * (1.0 - r / len) * (0.6 + 0.8 * hash(n + 47.0));
		if (r < len) near = min(near, off / max(w, 0.0005));
	}
	float core = r / (0.09 + 0.08 * jag(a * 0.8, 3.0));
	near = min(near, core);
	float line = abs(p.x + jag(p.y + 1.0, 5.0) * 0.14) / (0.10 * (1.0 - abs(p.y)) + 0.0005);
	line = abs(p.y) < open ? line : 9.0;
	float d = mix(near, min(line, r < 0.42 ? near * 1.3 : 9.0), furrow);
	float m = 1.0 - smoothstep(0.75, 1.1, d);
	float deep = 1.0 - smoothstep(0.0, 0.55, d);
	float dust = (1.0 - smoothstep(0.1, 0.8, r)) * 0.40;
	ALBEDO = mix(vec3(0.075, 0.060, 0.050), tint.rgb * 2.4, deep * deep * heat);
	ALPHA = max(m * mix(0.72, 0.95, heat), dust) * fade;
}
