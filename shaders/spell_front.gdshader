shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 effect_color : source_color = vec4(1.0, 0.48, 0.14, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float serration = sin(angle * 24.0 + progress * 4.0) * 0.012;
	float hot_edge = 1.0 - smoothstep(0.008, 0.038, abs(radius - 0.88 + serration));
	float tail = smoothstep(0.57, 0.88, radius) * (1.0 - smoothstep(0.88, 0.94, radius));
	float glyphs = pow(max(0.0, cos(angle * 24.0 - progress * 4.0)), 8.0)
		* (1.0 - smoothstep(0.015, 0.045, abs(radius - 0.69)));
	float fade = 1.0 - smoothstep(0.15, 1.0, progress);
	ALBEDO = mix(effect_color.rgb, vec3(1.0, 0.92, 0.78), hot_edge * 0.65) * 2.6;
	ALPHA = (hot_edge * 0.8 + tail * 0.22 + glyphs * 0.65) * fade;
}
