shader_type spatial;
// gun skin 16 on a gun model (generated; see skin_lib.gdshaderinc)
#define SKIN_ID 16
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D normal_tex : hint_normal;
uniform bool use_normal = false;
uniform float base_rough = 0.5;
uniform float base_metal = 0.3;
uniform mat4 to_gun;
uniform vec3 tint = vec3(1.0);
uniform float skin_glow = 1.0;
uniform float relief = 1.4;
varying vec3 skp;
varying vec3 skn;
#include "res://shaders/skins/skin_lib.gdshaderinc"
void vertex() {
	skp = (to_gun * vec4(VERTEX, 1.0)).xyz;
	skn = normalize(mat3(to_gun) * NORMAL);
}
void fragment() {
	vec4 a = texture(albedo_tex, UV) * albedo_color;
	float lum = dot(a.rgb, vec3(0.299, 0.587, 0.114));
	float detail = mix(1.0, clamp(lum * 2.2, 0.35, 1.15), 0.5);
	vec3 sc; vec3 se = vec3(0.0); float sr = base_rough; float sm = base_metal; float sh = 0.0;
	float ndv = abs(dot(normalize(NORMAL), normalize(-VERTEX)));
	skinShade(skp, normalize(skn), ndv, mod(TIME, 3600.0), sc, se, sr, sm, sh);
#if SKIN_ID >= 16
	NORMAL = sk_bump(VERTEX, NORMAL, sh, 0.0035 * relief);
#else
	if (use_normal) { NORMAL_MAP = texture(normal_tex, UV).rgb; }
#endif
	ALBEDO = sc * detail * tint;
	ROUGHNESS = sr;
	METALLIC = sm;
	EMISSION = se * skin_glow;
}
