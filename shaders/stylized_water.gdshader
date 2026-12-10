shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.50, 0.57, 0.86);
uniform vec4 deep_color : source_color = vec4(0.026, 0.17, 0.28, 0.94);
uniform vec4 foam_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform float wave_speed = 1.3;
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float w1 = sin(VERTEX.x * 1.6 + TIME * wave_speed) * 0.045;
	float w2 = cos(VERTEX.z * 1.9 - TIME * wave_speed * 0.85) * 0.04;
	VERTEX.y += w1 + w2;
}

void fragment() {
	float clock = TIME * wave_speed;
	vec2 k1 = vec2(2.1, 1.2);
	vec2 k2 = vec2(-0.8, 3.0);
	vec2 k3 = vec2(6.4, -4.7);
	float phase1 = dot(world_xz, k1) + clock;
	float phase2 = dot(world_xz, k2) - clock * 1.17;
	float phase3 = dot(world_xz, k3) + clock * 1.54;
	float fine = 1.0 - smoothstep(0.10, 0.30, length(fwidth(world_xz)));
	vec2 slope = cos(phase1) * k1 * 0.075 + cos(phase2) * k2 * 0.042
		+ cos(phase3) * k3 * fine * 0.012;
	vec3 wave_normal = normalize(vec3(-slope, 1.0));
	NORMAL_MAP = wave_normal * 0.5 + 0.5;

	vec3 lit_normal = normalize(TANGENT * wave_normal.x + BINORMAL * wave_normal.y + NORMAL * wave_normal.z);
	float fresnel = pow(1.0 - clamp(dot(lit_normal, VIEW), 0.0, 1.0), 4.0);
	float ripple = sin(phase1) * 0.53 + sin(phase2) * 0.32 + sin(phase3) * 0.15 * fine;
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, clamp(0.27 + ripple * 0.25 + fresnel * 0.48, 0.0, 1.0));
	float sparkle = smoothstep(0.65, 0.94, ripple) * (0.08 + fresnel * 0.11);
	ALBEDO = mix(water, foam_color.rgb, sparkle);
	ROUGHNESS = mix(0.15, 0.31, ripple * 0.5 + 0.5);
	METALLIC = 0.12;
	SPECULAR = 0.65;
	ALPHA = mix(shallow_color.a, deep_color.a, fresnel);
	EMISSION = foam_color.rgb * sparkle * 0.10;
}
