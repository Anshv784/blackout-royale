shader_type canvas_item;
// a soft horizontal glow blob (the loading bar's leading edge)
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(2.0, 2.0);
	float k = clamp(1.0 - length(d), 0.0, 1.0);
	COLOR = vec4(COLOR.rgb, COLOR.a * k * k);
}
