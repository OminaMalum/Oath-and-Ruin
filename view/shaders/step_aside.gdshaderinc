// Everything built steps aside when it stands between the eye and the champion:
// a clean round opening, never dots, so the camera need not jump off a wall.
global uniform vec4 hero;  // the champion's chest; w is 0 when nothing should open,
                           // and climbs past 1 as the eye sinks into a wall

void step_aside(vec3 at, vec3 eye) {
	vec3 to = hero.xyz - eye;
	float reach = length(to);
	vec3 way = to / max(reach, 0.01);
	float along = dot(at - eye, way);
	float side = length(at - eye - way * along);
	float wide = max(hero.w - 1.0, 0.0) * 14.0;
	float open = mix(0.35, 1.15, clamp(along / max(reach, 0.01), 0.0, 1.0)) + wide;
	if (along < reach - 0.7 && side < open * min(hero.w, 1.0)) { discard; }
}
