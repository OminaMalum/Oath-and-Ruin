shader_type spatial;
render_mode cull_back;
// Cut stone with light moving inside it. Facets facing the eye show the deep
// colour, edges catch the light. It dims up close so it never whites out the view.
uniform vec3 hue : source_color = vec3(0.25, 0.95, 0.9);
uniform float power = 1.0;
varying vec3 world;
varying vec3 facet;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facet = NORMAL;
}

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float cut = 0.5 + 0.5 * sin(dot(facet, vec3(7.0, 3.0, 5.0)));
	float vein = sin(world.y * 2.6 - TIME * 1.1 + sin(world.x * 3.1 + TIME * 0.6) * 1.3 + sin(world.z * 2.7) * 1.3);
	vein = smoothstep(0.35, 1.0, vein);
	float near = mix(0.35, 1.0, smoothstep(2.5, 14.0, length(VERTEX)));
	ALBEDO = hue * hue * mix(0.18, 0.5, cut);
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	EMISSION = hue * hue * (0.35 + 0.45 * cut + 0.9 * vein + 0.8 * edge * edge) * power * near;
}
