shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 base_color : source_color = vec4(0.24, 0.56, 0.22, 1.0);
uniform vec4 tip_color : source_color = vec4(0.46, 0.76, 0.28, 1.0);
uniform float sway_strength = 0.14;
uniform float sway_speed = 1.8;

void vertex() {
	float height_factor = clamp(VERTEX.y + 0.5, 0.0, 2.0);
	float phase = NODE_POSITION_WORLD.x * 0.6 + NODE_POSITION_WORLD.z * 0.5;
	VERTEX.x += sin(TIME * sway_speed + phase + VERTEX.y) * sway_strength * height_factor;
	VERTEX.z += cos(TIME * sway_speed * 0.8 + phase) * sway_strength * 0.6 * height_factor;
}

void fragment() {
	ALBEDO = mix(base_color.rgb, tip_color.rgb, clamp(UV.y, 0.0, 1.0));
	ROUGHNESS = 0.82;
	SPECULAR = 0.15;
}
