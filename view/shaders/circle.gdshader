shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Marks on the ground: spell warnings, aim circles, shock rings.
// mode 0 warning that fills, 1 thorns, 2 shock ring, 3 aim circle, 4 heavy slam
uniform int mode = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float fill = 0.0;
uniform float fade = 1.0;
uniform float radius = 3.0;
uniform sampler2D brush : repeat_enable;
float band(float d, float at, float w) { return 1.0 - smoothstep(w, w + 0.03 / 1.0, abs(d - at)); }
float hash(float n) { return fract(sin(n * 78.233) * 43758.5); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * radius * 1.06;
	float d = length(p);
	float a = atan(p.y, p.x);
	float n = texture(brush, p * 0.12 + TIME * 0.03).r;
	float ink = 0.0;
	float glow = 0.0;
	if (mode == 2) {
		float w = mix(0.9, 0.15, fill) * radius * 0.22;
		float at = fill * radius;
		w = min(w, at * 0.22);  // It is a ring from the first moment, never a disc.
		ink = smoothstep(at - w * 2.2, at, d) * (1.0 - smoothstep(at, at + 0.08, d)) * (0.6 + n * 0.7);
		glow = ink;
	} else {
		float edge = band(d, radius - 0.06, 0.045);
		float inside = 1.0 - smoothstep(radius - 0.05, radius, d);
		ink = edge;
		glow = edge;
		if (mode == 3) {
			ink = edge * 0.8 + inside * 0.10 + band(d, 0.0, 0.10) * 0.8;
		} else {
			float at = fill * radius;
			ink += inside * (0.16 + 0.12 * n);
			ink += inside * (1.0 - step(at, d)) * 0.24;
			ink += band(d, at, 0.03) * inside * 0.9;
			glow += band(d, at, 0.03) * inside;
		}
		if (mode == 0) {
			// Two rings with letters nobody should read aloud.
			float r1 = radius * 0.78;
			ink += band(d, r1, 0.02) * 0.8 + band(d, radius * 0.60, 0.015) * 0.6;
			float cells = floor(radius * 7.0);
			float s = (a / TAU + 0.5 + TIME * 0.02) * cells;
			vec2 q = vec2(fract(s) - 0.5, (d - radius * 0.69) / (radius * 0.07));
			float id = floor(s);
			float stem = step(abs(q.x + 0.12), 0.07) * step(abs(q.y), 0.85);
			float arm = step(abs(q.y - (hash(id) - 0.5) * 1.2 - q.x * (hash(id + 7.0) - 0.5) * 3.0), 0.16) * step(abs(q.x), 0.3);
			ink += clamp(stem + arm, 0.0, 1.0) * 0.8;
			float k = 6.28318 / 6.0;
			float hex = cos(floor(0.5 + (a - TIME * 0.1) / k) * k - (a - TIME * 0.1)) * d;
			ink += band(hex, radius * 0.42, 0.018) * 0.6;
		} else if (mode == 1) {
			float w = sin(a * 7.0 + d * 1.8 + n * 2.5) * 0.5 + 0.5;
			ink += inside * smoothstep(0.86, 0.95, w) * 0.7;
		} else if (mode == 4) {
			float c = abs(fract(a / TAU * 9.0 + n * 0.35) - 0.5);
			ink += inside * (1.0 - smoothstep(0.02, 0.06, c * d / radius)) * 0.6;
		}
	}
	ALBEDO = tint.rgb * (1.0 + glow * 1.6);
	ALPHA = clamp(ink, 0.0, 1.0) * tint.a * fade;
}
