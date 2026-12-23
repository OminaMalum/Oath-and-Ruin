shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Marks on the ground: spell warnings, aim circles, shock rings.
// mode 0 letters, 1 thorns, 2 shock ring, 3 aim circle, 4 broken floor, 5 links, 6 lamplight
uniform int mode = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 sign_hue : source_color = vec4(1.0);
uniform float fill = 0.0;
uniform float fade = 1.0;
uniform float radius = 3.0;
uniform sampler2D brush : repeat_enable;
float band(float d, float at, float w) { return 1.0 - smoothstep(w, w + min(0.03, w), abs(d - at)); }
float hash(float n) { return fract(sin(n * 78.233) * 43758.5); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * radius * 1.06;
	float d = length(p);
	float a = atan(p.y, p.x);
	float n = texture(brush, p * 0.12 + TIME * 0.03).r;
	float ink = 0.0;
	float glow = 0.0;
	if (mode == 2) {
		float w = mix(0.8, 0.15, fill) * radius * 0.12;
		float at = fill * radius;
		w = min(min(w, 0.22), at * 0.16);  // It is a ring from the first moment, never a disc.
		ink = smoothstep(at - w * 2.2, at, d) * (1.0 - smoothstep(at, at + 0.08, d)) * (0.6 + n * 0.7);
		glow = ink;
	} else {
		// The edge says exactly where it lands. Inside stays nearly clear, so
		// the bodies standing in it can still be read.
		float edge = band(d, radius - min(0.07, radius * 0.06), min(0.055, radius * 0.028));
		float inside = 1.0 - smoothstep(radius - 0.05, radius, d);
		float skirt = smoothstep(radius * 0.72, radius, d) * inside;
		ink = edge;
		glow = edge * 0.6;
		if (mode == 3) {
			ink = edge * 0.8 + inside * 0.05 + band(d, 0.0, 0.10) * 0.8;
		} else {
			float at = fill * radius;
			ink += skirt * (0.20 + 0.14 * n) + inside * 0.04;
			ink += band(d, at, 0.035) * inside * 0.7;
		}
		float inner = 0.0;  // the champion's own sign, thinner than the edge
		if (mode == 0) {
			// Ruinscribe: a line of letters and a six sided seal.
			float cells = floor(radius * 7.0);
			float s = (a / TAU + 0.5 + TIME * 0.02) * cells;
			vec2 q = vec2(fract(s) - 0.5, (d - radius * 0.86) / (radius * 0.06));
			float id = floor(s);
			float stem = step(abs(q.x + 0.12), 0.07) * step(abs(q.y), 0.85);
			float arm = step(abs(q.y - (hash(id) - 0.5) * 1.2 - q.x * (hash(id + 7.0) - 0.5) * 3.0), 0.16) * step(abs(q.x), 0.3);
			inner = clamp(stem + arm, 0.0, 1.0) * 0.8;
			float k = TAU / 6.0;
			float hex = cos(floor(0.5 + (a - TIME * 0.1) / k) * k - (a - TIME * 0.1)) * d;
			inner += band(hex, radius * 0.62, 0.025) * 0.6;
		} else if (mode == 1) {
			// Thornwright: thorns that point in from the rim.
			float cells = floor(radius * 6.0);
			float s = abs(fract(a / TAU * cells) - 0.5) * 2.0;
			float deep = 1.0 - (radius - d) / (radius * 0.24);
			inner = step(s, deep) * inside * 0.75;
		} else if (mode == 4) {
			// The Colossus: broken floor.
			float c = abs(fract(a / TAU * 9.0 + n * 0.35) - 0.5);
			inner = inside * (1.0 - smoothstep(0.02, 0.05, c * d / radius)) * 0.6;
		} else if (mode == 5) {
			// Chainbound: links laid round the rim, and lines that pull to the middle.
			float cells = floor(radius * 4.0);
			vec2 q = vec2((fract(a / TAU * cells + TIME * 0.05) - 0.5) * TAU * radius / cells, d - radius * 0.86);
			vec2 e = abs(q) - vec2(TAU * radius / cells * 0.26, 0.0);
			float link = length(vec2(max(e.x, 0.0), e.y));
			inner = band(link, 0.15, 0.045) * 0.9;
			float ray = abs(fract(a / TAU * 9.0) - 0.5) * TAU / 9.0 * d;
			inner += (1.0 - smoothstep(0.02, 0.05, ray)) * step(d, radius * 0.7) * step(0.5, fract(d * 1.4 + TIME * 1.6)) * 0.5;
		} else if (mode == 6) {
			// Lanternkeeper: warm light on the floor, brightest at the lamp.
			inner = inside * pow(1.0 - d / radius, 1.3) * (0.42 + 0.12 * n);
			float petal = cos(a * 8.0) * 0.06 + 0.52;
			inner += band(d, radius * petal, 0.03) * 0.5;
		}
		ALBEDO = mix(tint.rgb * (1.0 + glow), sign_hue.rgb, clamp(inner, 0.0, 1.0) * (1.0 - edge));
		ALPHA = clamp(ink + inner, 0.0, 1.0) * tint.a * fade;
	}
	if (mode == 2) {
		ALBEDO = tint.rgb * (1.0 + glow * 0.7);
		ALPHA = clamp(ink, 0.0, 1.0) * tint.a * fade;
	}
}
