shader_type spatial;
#include "step_aside.gdshaderinc"
// Wood, cloth trim, rocks and furniture: one picture, no moss.
uniform sampler2D albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metal = 0.0;
uniform float rough = 0.9;
void fragment() {
	if (!IN_SHADOW_PASS) { step_aside((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD); }
	ALBEDO = texture(albedo, UV).rgb * tint;
	METALLIC = metal;
	ROUGHNESS = rough;
}
