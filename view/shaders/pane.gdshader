shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A shield made of light: a bright rim, a faint field and a bar down the middle.
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D brush : repeat_enable;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float rim = smoothstep(0.72, 0.92, max(q.x, q.y));
	float bar = smoothstep(0.10, 0.04, abs(UV.x - 0.5)) + smoothstep(0.07, 0.03, abs(UV.y - 0.36));
	float n = texture(brush, UV * vec2(0.7, 0.5) + vec2(0.0, TIME * 0.2)).r;
	ALBEDO = tint.rgb * (1.2 + rim * 1.4);
	ALPHA = clamp(rim * 0.8 + min(bar, 1.0) * 0.35 + 0.10 + n * 0.12, 0.0, 1.0) * tint.a;
}
