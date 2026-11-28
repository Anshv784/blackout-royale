shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// a rain puddle: a wet sheen smoother than the concrete, shaped by the web's alpha map
uniform sampler2D mask : hint_default_white;
uniform vec4 tint : source_color = vec4(0.169, 0.212, 0.275, 1.0);
uniform float opacity = 0.5;
void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.08;
	METALLIC = 0.15;
	ALPHA = texture(mask, UV).r * opacity;
}
