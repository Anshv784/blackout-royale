shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// a tuft of blades cut out of a quad, swaying a little in the wind
uniform float wind = 0.08;
varying float tip;
void vertex() {
	tip = UV.y < 0.5 ? (1.0 - UV.y * 2.0) : 0.0;
	float k = 1.0 - UV.y;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.7 + world.x * 0.7 + world.z * 0.5) * wind * k * k;
}
void fragment() {
	float x = UV.x * 5.0;
	float blade = abs(fract(x) - 0.5) * 2.0;           // 0 at a blade's middle, 1 between blades
	float width = (1.0 - UV.y) * 0.9 + 0.05;           // blades narrow to a point at the top
	if (blade > 1.0 - width * (0.6 + 0.4 * sin(floor(x) * 12.9898))) discard;
	if (UV.y < 0.15 * (0.5 + 0.5 * sin(floor(x) * 4.1))) discard; // ragged tips
	ALBEDO = COLOR.rgb * mix(0.55, 1.15, 1.0 - UV.y);
	ROUGHNESS = 1.0;
}
