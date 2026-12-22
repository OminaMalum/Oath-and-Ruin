shader_type sky;
// A painted autumn evening: warm at the sun, cool above, slow banked clouds.
uniform vec3 zenith : source_color = vec3(0.23, 0.38, 0.55);
uniform vec3 middle : source_color = vec3(0.60, 0.68, 0.72);
uniform vec3 horizon : source_color = vec3(0.98, 0.80, 0.58);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.90, 0.78);
uniform vec3 cloud_dark : source_color = vec3(0.50, 0.50, 0.60);
uniform sampler2D noise : repeat_enable, filter_linear;
void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, middle, smoothstep(0.0, 0.22, y));
	c = mix(c, zenith, smoothstep(0.15, 0.85, y));
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	c += LIGHT0_COLOR * (pow(sun, 6.0) * 0.22 + pow(sun, 60.0) * 0.5);
	if (EYEDIR.y > 0.01) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.18);
		float a = texture(noise, p * 0.09 + TIME * 0.0006).r;
		float b = texture(noise, p * 0.23 - TIME * 0.0004).r;
		float d = a * 0.68 + b * 0.32;
		float cover = smoothstep(0.50, 0.66, d);
		float lit = smoothstep(0.75, 0.48, texture(noise, p * 0.09 + TIME * 0.0006 + LIGHT0_DIRECTION.xz * 0.03).r * 0.7 + b * 0.3);
		c = mix(c, mix(cloud_dark, cloud_lit + LIGHT0_COLOR * pow(sun, 4.0) * 0.4, lit), cover * smoothstep(0.01, 0.16, EYEDIR.y) * 0.9);
	}
	if (!AT_CUBEMAP_PASS) {
		c += LIGHT0_COLOR * smoothstep(0.9988, 0.9994, sun) * 5.0;
	}
	COLOR = mix(c, vec3(0.42, 0.36, 0.28), smoothstep(0.0, -0.15, EYEDIR.y));
}
