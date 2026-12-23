shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Plates of light that circle a guarded body: a bright rim, almost nothing inside.
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	// The corners are cut, like a plate of armor.
	float d = max(max(q.x, q.y), (q.x + q.y) * 0.72);
	float rim = smoothstep(0.80, 0.92, d) * (1.0 - smoothstep(0.96, 1.0, d));
	float fill = (1.0 - smoothstep(0.90, 0.96, d)) * (0.10 + 0.10 * UV.y);
	ALBEDO = tint.rgb * (1.0 + rim);
	ALPHA = clamp(rim + fill, 0.0, 1.0) * tint.a * fade;
}
