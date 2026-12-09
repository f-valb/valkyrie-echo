shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec4 portal_color : source_color = vec4(0.28, 0.78, 1.0, 0.9);

void fragment() {
	float swirl = sin(UV.x * 18.0 + TIME * 4.5 - UV.y * 8.0) * 0.5 + 0.5;
	float vertical_fade = smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.1, UV.y);
	float bands = smoothstep(0.25, 0.9, swirl);
	ALBEDO = portal_color.rgb * (1.8 + bands * 1.4);
	ALPHA = vertical_fade * (0.35 + bands * 0.55) * portal_color.a;
}
