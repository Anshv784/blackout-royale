shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// a soft round contact shadow
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = 0.7 * clamp(1.0 - d, 0.0, 1.0) * clamp(1.0 - d, 0.0, 1.0);
}
