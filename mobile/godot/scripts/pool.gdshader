shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// a lamp's warm pool on the ground: bright in the middle, gone by the edge
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float k = clamp(1.0 - d, 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.78, 0.48) * k * k * 0.32;
}
