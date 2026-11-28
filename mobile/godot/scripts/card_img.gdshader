shader_type canvas_item;
// a menu card's picture: rounded corners, faded to the card colour on the left so the label reads
uniform vec2 size = vec2(300.0, 70.0);
uniform float radius = 12.0;
uniform vec4 base : source_color = vec4(0.03, 0.035, 0.055, 1.0);
uniform float fade_to = 0.85;
void fragment() {
	vec4 img = texture(TEXTURE, UV);
	vec2 p = UV * size;
	vec2 q = abs(p - size * 0.5) - (size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) - radius;
	float mask = clamp(0.5 - d, 0.0, 1.0);
	float k = smoothstep(0.38, fade_to, UV.x);
	vec3 c = mix(base.rgb, img.rgb, k * 0.9);
	COLOR = vec4(c, mask * 0.95);
}
