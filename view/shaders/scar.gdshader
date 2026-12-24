shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, blend_mix;
// Paving broken by a blow. The stone splits into plates: long ones that point at
// the blow, cut across where they snapped. Light shows at the bottom, then cools.
uniform vec4 tint : source_color = vec4(1.0);
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float open = 1.0;
uniform float seed = 0.0;
// 0 a star around the blow, 1 one long furrow along it.
uniform float furrow = 0.0;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;

vec2 hash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p + seed) * 43758.5453);
}

// Distance to the nearest seam between plates, which plate this is, and how wide
// that seam came open. Many stay shut: stone never splits evenly.
// `turns` is how many plates fit around, so the pattern closes on itself.
vec4 plates(vec2 p, float turns) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 best = vec2(0.0);
	vec2 id = vec2(0.0);
	float near = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 who = cell + g;
		who.x = mod(who.x, turns);
		vec2 r = g + 0.04 + 0.92 * hash(who) - f;
		float d = dot(r, r);
		if (d < near) { near = d; best = r; id = who; }
	}
	float seam = 9.0;
	float wide = 0.0;
	for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 who = cell + g;
		who.x = mod(who.x, turns);
		vec2 r = g + 0.04 + 0.92 * hash(who) - f;
		vec2 apart = r - best;
		if (dot(apart, apart) < 0.0001) { continue; }
		float d = dot(0.5 * (best + r), normalize(apart));
		if (d < seam) {
			seam = d;
			// Seams that point at the blow open. The ones across it mostly do not.
			float along = abs(normalize(apart).x);
			wide = smoothstep(0.18, 0.85, hash(who + id).x * 0.55 + along * 0.55);
		}
	}
	return vec4(seam, id, wide);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// How far out this spot is: a circle for a star, a long narrow boat for a furrow.
	float star = length(p);
	float boat = max(abs(p.y), 0.0) + pow(abs(p.x) * 2.6, 1.3);
	float out_ = mix(star, boat, furrow);
	const float ROUND = 13.0;
	// Broken edges are ragged, never one clean stroke.
	vec2 rag = vec2(texture(brush, p * 1.7 + seed).r, texture(brush, p.yx * 1.7 - seed).r) - 0.5;
	float turn = (atan(p.x, -p.y) / 6.28318 + 0.5) * ROUND;
	vec4 a = plates(vec2(turn, log(star + 0.10) * 1.25 + 9.0) + rag * 0.26, ROUND);
	vec4 b = plates(vec2(p.x * 7.0 + 40.0, p.y * 2.6 + 40.0) + rag * 0.4, 997.0);
	vec4 s = furrow > 0.5 ? b : a;
	vec2 luck = hash(s.yz + 3.7);
	// Every plate decides for itself whether the blow reached it, so the rim is ragged.
	float reach = (0.52 + 0.48 * luck.x) * open;
	float in_ = 1.0 - smoothstep(reach - 0.10, reach, out_);
	float width = (0.125 * pow(max(1.0 - out_, 0.0), 1.1) + 0.010) * s.w;
	float px = fwidth(s.x) * 0.8;
	float gap = (1.0 - smoothstep(width - px, width + px, s.x)) * in_ * smoothstep(0.02, 0.2, s.w);
	float deep = (1.0 - smoothstep(0.0, width * 0.75 + 0.0001, s.x)) * in_;
	// Under the blow itself the stone is crushed to grit, not cut out.
	float grit = texture(brush, p * 5.0 + seed).r;
	float pit = (1.0 - smoothstep(0.03, 0.20 + 0.10 * rag.x, star + (grit - 0.5) * 0.16)) * (1.0 - furrow);
	// Plates tip: some catch the light, some fall into shade.
	float tip = (luck.y - 0.5) * in_ * (1.0 - out_);
	float dust = (1.0 - smoothstep(0.05, 0.75, out_)) * 0.24;
	vec3 floor_ = mix(vec3(0.10, 0.08, 0.065), vec3(0.72, 0.64, 0.52), step(0.0, tip));
	float shade = max(dust, abs(tip) * 0.75);
	float dark = max(gap, pit);
	vec3 pitch = mix(vec3(0.045, 0.036, 0.030), tint.rgb * 1.9, deep * heat * heat * (0.35 + 0.65 * (1.0 - out_)));
	pitch = mix(pitch, vec3(0.13, 0.105, 0.085) * (0.5 + grit), pit * (1.0 - heat * heat));
	ALBEDO = mix(floor_, pitch, dark);
	ALPHA = max(max(gap * 0.92, pit * 0.72), shade) * fade * (1.0 - smoothstep(0.92, 1.0, max(abs(p.x), abs(p.y))));
}
