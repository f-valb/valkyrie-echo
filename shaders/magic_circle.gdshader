shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform sampler2D circle_tex : source_color;
uniform vec4 rune_color : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform float spin_speed = 1.2;
uniform float intensity = 2.2;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float a = TIME * spin_speed;
	float ca = cos(a);
	float sa = sin(a);
	vec2 rot_uv = vec2(
		centered.x * ca - centered.y * sa,
		centered.x * sa + centered.y * ca
	) + vec2(0.5);
	vec4 tex = texture(circle_tex, rot_uv);
	float pulse = 0.82 + 0.18 * sin(TIME * 5.0);
	ALBEDO = rune_color.rgb * intensity * pulse;
	ALPHA = tex.a * rune_color.a;
}
