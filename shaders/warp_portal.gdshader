shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec4 portal_color : source_color = vec4(0.28, 0.78, 1.0, 0.9);
uniform bool soft_column = false;

void fragment() {
	float swirl = sin(UV.x * 18.0 + TIME * 4.5 - UV.y * 8.0) * 0.5 + 0.5;
	float vertical_fade = smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.1, UV.y);
	float bands = smoothstep(0.25, 0.9, swirl);
	if (soft_column) {
		float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
		float filament = smoothstep(0.68, 0.95, swirl);
		float taper = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
		ALBEDO = portal_color.rgb * (0.65 + filament * 0.25);
		ALPHA = taper * (0.035 + filament * 0.10 + fresnel * 0.33) * portal_color.a;
	} else {
		ALBEDO = portal_color.rgb * (1.8 + bands * 1.4);
		ALPHA = vertical_fade * (0.35 + bands * 0.55) * portal_color.a;
	}
}
