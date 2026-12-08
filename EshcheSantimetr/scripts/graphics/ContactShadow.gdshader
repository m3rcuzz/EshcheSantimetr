shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 0.29;

void fragment() {
	vec2 xy = (UV - vec2(0.5)) * 2.0;
	float capsule = length(vec2(max(abs(xy.x) - 0.45, 0.0) / 0.55, xy.y));
	ALBEDO = vec3(0.047, 0.038, 0.047);
	ALPHA = (1.0 - smoothstep(0.13, 1.0, capsule)) * opacity;
}
