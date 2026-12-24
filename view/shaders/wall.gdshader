shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A ring of fire that stands up from the floor and rolls outward.
uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform float radius = 5.0;
uniform float tall = 2.4;
uniform float open = 1.0;   // how much of the radius it has reached
uniform float fade = 1.0;
uniform float lean = 0.5;   // the tips trail behind the foot
uniform float seed = 0.0;
uniform float line = 0.0;   // above nought it is a straight curtain this long, not a ring
uniform sampler2D brush : repeat_enable;
varying float away;

void vertex() {
	float r = radius * open;
	float w = sin(UV.x * 44.0 + TIME * 9.0 + seed) * 0.10 + sin(UV.x * 81.0 - TIME * 13.0) * 0.06;
	vec2 way = VERTEX.xz;
	VERTEX = vec3(way.x * (r - lean * UV.y * tall * 0.5 + w * UV.y), UV.y * tall, way.y * (r - lean * UV.y * tall * 0.5 + w * UV.y));
	if (line > 0.0) VERTEX = vec3(w * 2.2 * UV.y, UV.y * tall, -UV.x * line * open);
	away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	float k = line > 0.0 ? line * 0.28 : max(floor(radius * 0.9), 2.0);
	float a = texture(brush, vec2(UV.x * k * 0.5, UV.y * 0.30 + TIME * 0.75 + seed)).r;
	float b = texture(brush, vec2(UV.x * k * 1.5 + 0.3, UV.y * 0.55 + TIME * 1.35)).r;
	float n = a * 0.62 + b * 0.38;
	// Tongues: solid at the foot, torn toward the tips.
	float body = n * 1.15 + 0.22 - UV.y * 1.2;
	body -= (1.0 - fade) * 1.1;
	float shape = smoothstep(0.02, 0.16, body);
	float heat = smoothstep(0.62, 1.15, body);
	vec3 c = mix(tint.rgb * 0.45, tint.rgb * 1.5, smoothstep(0.05, 0.6, body));
	ALBEDO = mix(c, core.rgb * 1.5, heat * 0.85);
	// It never fills the lens of someone standing in it.
	ALPHA = shape * tint.a * mix(0.62, 0.9, smoothstep(0.1, 0.7, body)) * smoothstep(0.8, 3.2, away);
}
