shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// fades along the beam (UV.y) and towards the edges (view angle), like dust in torchlight
void fragment() {
	float along = 1.0 - UV.y;
	float edge = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = vec3(0.85, 0.9, 1.0);
	ALPHA = 0.06 * along * along * edge;
}
