shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// light falling through damp air under a lamp (web: lampCones): brightest at the bulb, gone at the
// ground, soft at the silhouette
uniform vec3 color : source_color = vec3(1.0, 0.78, 0.47);
uniform float level = 1.0;
varying float h;
void vertex() { h = clamp(VERTEX.y / 3.1 + 0.5, 0.0, 1.0); }
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = pow(h, 1.8) * pow(face, 2.5) * 0.045 * level;
	ALBEDO = color * a;
}
