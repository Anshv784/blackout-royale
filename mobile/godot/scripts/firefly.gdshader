shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// a firefly (web: Fireflies): drifts, pulses, glows yellow-green; one quad per fly, facing the camera
uniform float t = 0.0;
varying float a;
void vertex() {
	float ph = COLOR.r * 100.0;
	vec3 drift = vec3(sin(t * 0.4 + ph) * 0.6, sin(t * 0.9 + ph * 1.7) * 0.25, cos(t * 0.35 + ph) * 0.6);
	a = pow(max(0.0, sin(t * 1.3 + ph * 2.1)), 6.0);
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + drift;
	vec4 v = VIEW_MATRIX * vec4(centre, 1.0);
	v.xy += VERTEX.xy * 0.09;
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	float d = length(UV - 0.5);
	float k = smoothstep(0.5, 0.0, d) * a;
	ALBEDO = vec3(0.85, 1.0, 0.45) * k;
}
