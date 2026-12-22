shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A door made of light: a bright frame, a faint field, two hinge straps and a keyhole.
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D brush : repeat_enable;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float rim = smoothstep(0.80, 0.90, max(q.x, 1.0 - (1.0 - q.y) * 2.1));
	float strap = smoothstep(0.045, 0.03, min(abs(UV.y - 0.22), abs(UV.y - 0.78)));
	vec2 k = (UV - vec2(0.5, 0.47)) * vec2(0.6, 1.25);
	float key = max(smoothstep(0.065, 0.055, length(k)), step(abs(k.x), 0.022 + k.y * 0.12) * step(0.0, k.y) * step(k.y, 0.17));
	float n = texture(brush, UV * vec2(0.7, 0.5) + vec2(0.0, TIME * 0.2)).r;
	ALBEDO = tint.rgb * (1.2 + rim * 1.4);
	ALPHA = clamp(rim * 0.8 + strap * 0.35 + key * 0.8 + 0.07 + n * 0.12, 0.0, 1.0) * tint.a;
}
