shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Plates of light that circle a guarded body: a soft edge and a sheen.
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	// The corners are cut, like a plate of armor.
	float d = max(max(q.x, q.y), (q.x + q.y) * 0.72);
	float rim = smoothstep(0.66, 0.95, d) * (1.0 - smoothstep(0.96, 1.0, d));
	// Lit from below, with a slow sheen across it, so it reads as a pane and
	// never as a bent wire.
	float sheen = smoothstep(0.25, 0.0, abs(fract(UV.x * 0.5 - UV.y * 0.25 - TIME * 0.35) - 0.5));
	float fill = (1.0 - smoothstep(0.90, 0.96, d)) * (0.16 + 0.30 * UV.y * UV.y + 0.30 * sheen);
	ALBEDO = tint.rgb;
	ALPHA = clamp(rim * 0.42 + fill, 0.0, 0.7) * tint.a * fade;
}
