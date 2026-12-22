shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The air a weapon has just cut. UV.x is age, UV.y runs from the grip to the tip.
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D brush : repeat_enable;
void fragment() {
	float streaks = texture(brush, vec2(UV.x * 0.35, UV.y * 1.6)).r;
	float across = smoothstep(0.0, 0.7, UV.y);
	float age = 1.0 - UV.x;
	float a = age * age * across * smoothstep(0.1, 0.8, streaks + UV.y * 0.5) * COLOR.a;
	float rim = smoothstep(0.86, 1.0, UV.y) * age;
	ALBEDO = mix(tint.rgb, vec3(1.0), rim * 0.7) * (0.8 + rim * 2.2);
	ALPHA = clamp(a * tint.a, 0.0, 1.0);
}
