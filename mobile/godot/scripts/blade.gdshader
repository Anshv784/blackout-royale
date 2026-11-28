shader_type spatial;
render_mode cull_disabled, specular_disabled;
// the web's grass blade (Meadow.tsx grassMaterial): lit like everything else, a slow swell rolling
// across the field plus a quick flutter; dark at the root, green to straw at the tip
uniform float t = 0.0;
varying float vh;
void vertex() {
	vh = VERTEX.y;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float swell = sin(t * 1.3 + root.x * 0.35 + root.z * 0.22) * 0.5 + 0.5;
	float flutter = sin(t * 4.1 + root.x * 3.1 + root.z * 2.3) * 0.25;
	float bend = (swell * 0.9 + flutter) * VERTEX.y * VERTEX.y * 0.32;
	mat3 inv = transpose(mat3(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz, MODEL_MATRIX[2].xyz));
	VERTEX += inv * vec3(bend, -abs(bend) * 0.35, bend * 0.45);
}
void fragment() {
	// both sides of a blade face the light like the web's double-sided material
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = COLOR.rgb * mix(0.28, 1.15, smoothstep(0.0, 1.0, vh));
	ROUGHNESS = 0.85;
}
