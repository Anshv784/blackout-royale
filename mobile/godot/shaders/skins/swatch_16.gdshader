shader_type canvas_item;
// gun skin 16 as a picker swatch: the same shader on a curved strip (generated)
#define SKIN_ID 16
uniform vec2 size = vec2(160.0, 90.0);
uniform float radius = 10.0;
#include "res://shaders/skins/skin_lib.gdshaderinc"
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float y = uv.y * 2.0 - 1.0;
	vec3 n = normalize(vec3(0.0, y * 0.9, sqrt(max(0.0, 1.0 - y * y * 0.81))));
	vec3 p = vec3(0.24 + uv.x * 0.36, -0.08 + uv.y * 0.24, n.z * 0.02);
	vec3 col; vec3 emi = vec3(0.0); float rough = 0.5; float metal = 0.1; float hgt = 0.0;
	skinShade(p, vec3(0.0, 0.0, 1.0), n.z, mod(TIME, 3600.0), col, emi, rough, metal, hgt);
#if SKIN_ID >= 16
	n = sk_bump(p, n, hgt, 0.0035);
#endif
	vec3 L = normalize(vec3(-0.3, 0.75, 0.6));
	float diff = max(dot(n, L), 0.0);
	vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
	float spec = pow(max(dot(n, H), 0.0), mix(8.0, 90.0, 1.0 - rough)) * (1.0 - rough) * mix(0.35, 1.0, metal);
	vec3 base = col * (1.0 - metal * 0.5);
	vec3 c = base * (0.18 + 0.95 * diff) + mix(vec3(1.0), col, metal) * spec * 0.9 + emi;
	c += vec3(0.35, 0.45, 0.7) * pow(1.0 - n.z, 3.0) * 0.25;
	c = pow(aces(c), vec3(1.0 / 2.2));
	vec2 px = UV * size;
	vec2 q = abs(px - size * 0.5) - (size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) - radius;
	COLOR = vec4(c, clamp(0.5 - d, 0.0, 1.0));
}
