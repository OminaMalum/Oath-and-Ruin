shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A weapon's sweep. UV.x runs along the swing, UV.y from hand to tip.
uniform vec4 tint : source_color = vec4(1.0);
uniform float t = 0.0;
uniform sampler2D brush : repeat_enable;
void fragment() {
	float head = t * 1.6;
	float tail = head - 0.75;
	float body = smoothstep(tail, head, UV.x) * (1.0 - smoothstep(head - 0.02, head + 0.03, UV.x));
	float streaks = texture(brush, vec2(UV.x * 0.6 - t * 0.3, UV.y * 1.7)).r;
	float across = smoothstep(0.0, 0.75, UV.y) * (1.0 - smoothstep(0.93, 1.0, UV.y));
	float a = body * across * smoothstep(0.15, 0.75, streaks + UV.y * 0.45) * (1.0 - smoothstep(0.7, 1.0, t));
	float rim = smoothstep(0.80, 0.95, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
	ALBEDO = mix(tint.rgb, vec3(1.0), rim * 0.6) * (1.0 + rim * 2.0);
	ALPHA = a * tint.a;
}
