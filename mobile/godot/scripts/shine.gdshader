shader_type canvas_item;
// a soft diagonal highlight sweeping across, then a pause (like the web's PLAY button),
// kept inside the button's rounded corners
uniform vec2 size = vec2(400.0, 96.0);
uniform float radius = 16.0;
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 px = UV * size;
	float inside = step(rbox(px - size * 0.5, size * 0.5, radius), 0.0);
	float p = fract(TIME / 3.2) * 1.8 - 0.4;
	float d = UV.x - p + (UV.y - 0.5) * 0.35;
	float k = smoothstep(0.12, 0.0, abs(d));
	COLOR = vec4(1.0, 1.0, 1.0, k * 0.42 * inside);
}
