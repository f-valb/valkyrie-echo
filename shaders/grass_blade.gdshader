shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 color_root : source_color = vec4(0.16, 0.34, 0.12, 1.0);
uniform vec4 color_tip : source_color = vec4(0.52, 0.78, 0.26, 1.0);
uniform float wind_speed = 2.2;
uniform float wind_strength = 0.16;

varying float v_height;
varying float v_hue;
varying float v_flower;

void vertex() {
	// Blade mesh has y in [0..1]
	v_height = clamp(VERTEX.y, 0.0, 1.0);
	v_hue = INSTANCE_CUSTOM.r;
	v_flower = INSTANCE_CUSTOM.g;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * wind_speed + wp.x * 0.45 + wp.z * 0.35) * 0.7
	           + sin(TIME * wind_speed * 1.9 + wp.x * 0.9 - wp.z * 0.6) * 0.3;
	float bend = v_height * v_height * wind_strength;
	VERTEX.x += gust * bend;
	VERTEX.z += gust * bend * 0.55;
	// Upward-biased normal for lush soft stylized grass lighting
	NORMAL = normalize(vec3(0.0, 0.88, 0.12));
}

void fragment() {
	vec3 root = color_root.rgb * mix(0.86, 1.14, v_hue);
	vec3 tip = color_tip.rgb * mix(0.90, 1.16, v_hue);
	// Warm golden/floral accent on select blades
	if (v_flower > 0.88) {
		tip = mix(tip, vec3(0.98, 0.86, 0.32), smoothstep(0.55, 0.95, v_height));
	} else if (v_flower > 0.80) {
		tip = mix(tip, vec3(0.96, 0.54, 0.72), smoothstep(0.60, 0.95, v_height));
	}
	ALBEDO = mix(root, tip, smoothstep(0.0, 1.0, v_height));
	ROUGHNESS = 0.68;
	SPECULAR = 0.25;
	BACKLIGHT = tip * 0.32;
}
