shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
// What is left of a body that would block the player's view: its edge, in the
// colour of its side, and a breath of the same colour inside.
uniform vec3 hue : source_color = vec3(1.0);
uniform float power = 1.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = hue * 1.2;
	ALPHA = (0.05 + 0.5 * f) * power;
}
