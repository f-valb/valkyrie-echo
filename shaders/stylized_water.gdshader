shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.62, 0.78, 0.86);
uniform vec4 deep_color : source_color = vec4(0.05, 0.28, 0.48, 0.94);
uniform vec4 foam_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform float wave_speed = 1.3;

void vertex() {
	float w1 = sin(VERTEX.x * 1.6 + TIME * wave_speed) * 0.045;
	float w2 = cos(VERTEX.z * 1.9 - TIME * wave_speed * 0.85) * 0.04;
	VERTEX.y += w1 + w2;
}

void fragment() {
	vec2 uv = UV * 10.0;
	float r1 = sin(uv.x * 3.1 + TIME * 1.7) * cos(uv.y * 2.7 - TIME * 1.3);
	float r2 = sin((uv.x + uv.y) * 4.5 - TIME * 2.2);
	float ripple = (r1 + r2) * 0.25 + 0.5;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, clamp(ripple * 0.7 + fresnel * 0.6, 0.0, 1.0));
	float sparkle = smoothstep(0.86, 0.98, ripple) * 0.55;
	ALBEDO = mix(water, foam_color.rgb, sparkle);
	ROUGHNESS = 0.12;
	METALLIC = 0.2;
	SPECULAR = 0.85;
	ALPHA = mix(shallow_color.a, deep_color.a, 0.5);
	EMISSION = foam_color.rgb * sparkle * 0.35;
}
