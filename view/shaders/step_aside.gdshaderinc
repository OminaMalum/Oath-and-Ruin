// Everything built steps aside when it stands between the eye and the champion:
// it thins out in a fine dot pattern, so the camera never has to jump off a wall.
global uniform vec4 hero;  // the champion's chest; w is 0 when nothing should thin,
                           // and climbs past 1 as the eye sinks into a wall

void step_aside(vec3 at, vec3 eye, vec2 dot_at) {
	vec3 to = hero.xyz - eye;
	float reach = length(to);
	vec3 way = to / max(reach, 0.01);
	float along = dot(at - eye, way);
	float side = length(at - eye - way * along);
	float wide = max(hero.w - 1.0, 0.0) * 14.0;
	float open = mix(0.2, 0.9, clamp(along / max(reach, 0.01), 0.0, 1.0)) + wide;  // a cone: only what is truly in the way
	float gone = smoothstep(reach - 0.6, reach - 0.9, along) * smoothstep(open + 0.12, open, side) * min(hero.w, 1.0);
	float grain = fract(52.9829189 * fract(dot(floor(dot_at), vec2(0.06711056, 0.00583715))));
	if (grain < gone) { discard; }
}

// A foe between the eye and the champion goes thin, never quite away.
void body_aside(vec3 at, vec3 eye, vec2 dot_at) {
	vec3 to = hero.xyz - eye;
	float reach = length(to);
	vec3 way = to / max(reach, 0.01);
	float along = dot(at - eye, way);
	float side = length(at - eye - way * along);
	float gone = smoothstep(reach - 0.9, reach - 1.6, along) * smoothstep(1.3, 1.0, side) * min(hero.w, 1.0) * 0.75;
	float grain = fract(52.9829189 * fract(dot(floor(dot_at), vec2(0.06711056, 0.00583715))));
	if (grain < gone) { discard; }
}
