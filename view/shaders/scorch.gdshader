shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Floor that has been burned: a dark, ragged patch with embers that die slowly.
uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform float radius = 5.0;
uniform float open = 1.0;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float hollow = 0.0;  // 1 leaves the middle clean, burned only at the rim
uniform float seed = 0.0;
uniform sampler2D brush : repeat_enable;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p) / max(open, 0.01);
	vec2 q = p * radius;
	float n = texture(brush, q * 0.085 + seed).r;
	float f = texture(brush, q * 0.31 - seed).r;
	float ragged = r + (n - 0.5) * 0.30 + (f - 0.5) * 0.10;
	float body = 1.0 - smoothstep(0.72, 0.86, ragged);
	body *= mix(1.0, smoothstep(0.35, 0.80, ragged), hollow);
	// Thin bright seams where the brush turns, breathing while they last.
	float seam = 1.0 - smoothstep(0.0, 0.11, abs(f - 0.55 + (n - 0.5) * 0.25));
	float rim = 1.0 - smoothstep(0.0, 0.05, abs(ragged - 0.79));
	float lit = max(seam * body * (0.6 + 0.4 * sin(TIME * 5.0 + n * 20.0)), rim * 0.9) * heat;
	ALBEDO = mix(vec3(0.045, 0.035, 0.032), tint.rgb * 2.2, clamp(lit, 0.0, 1.0));
	ALPHA = clamp(max(body * (0.34 + 0.30 * (1.0 - f)), lit * 0.95), 0.0, 1.0) * fade;
}
