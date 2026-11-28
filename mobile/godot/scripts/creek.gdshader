shader_type spatial;
render_mode cull_disabled;
// the web's creek: clear, slightly murky water over a stony bed, ripples drifting downstream
uniform float t = 0.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	ALBEDO = vec3(0.075, 0.188, 0.227);
	ALPHA = 0.82;
	METALLIC = 0.55;
	ROUGHNESS = 0.1;
	float r1 = sin(w.x * 7.0 + w.z * 3.0 - t * 1.6);
	float r2 = sin(w.z * 9.0 - w.x * 2.0 - t * 2.3);
	vec3 n = normalize(vec3(r1 * 0.06, 1.0, r2 * 0.06));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
