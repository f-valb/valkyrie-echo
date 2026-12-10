shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_a : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D albedo_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_b : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint_a : source_color = vec4(1.0);
uniform vec4 tint_b : source_color = vec4(1.0);
uniform float uv_scale_a = 18.0;
uniform float uv_scale_b = 14.0;
uniform float blend_strength = 0.42;
uniform float puddle_strength = 0.0;
uniform float normal_depth = 1.35;
uniform float hill_height = 5.5;
uniform float flat_radius = 24.5;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(wp.xz);
	float edge = smoothstep(flat_radius, flat_radius + 14.0, dist);
	if (edge > 0.001 && hill_height > 0.01) {
		float h = (fbm(wp.xz * 0.075) * 0.75 + vnoise(wp.xz * 0.16) * 0.25) * hill_height * edge;
		VERTEX.y += h;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = UV * uv_scale_a;
	vec2 uv_b = UV * uv_scale_b;

	vec3 col_a = texture(albedo_a, uv_a).rgb * tint_a.rgb;
	vec3 col_b = texture(albedo_b, uv_b).rgb * tint_b.rgb;
	vec3 nrm_a = texture(normal_a, uv_a).rgb;
	vec3 nrm_b = texture(normal_b, uv_b).rgb;
	float rgh_a = texture(roughness_a, uv_a).r;
	float rgh_b = texture(roughness_b, uv_b).r;

	float macro = fbm(world_pos.xz * 0.14);
	float detail = vnoise(world_pos.xz * 0.66 + vec2(18.0, 5.0));
	float flecks = vnoise(world_pos.xz * 2.4);
	float slope_mask = smoothstep(0.6, 2.8, world_pos.y);
	float blend = clamp(smoothstep(0.31, 0.67, macro * 0.60 + detail * 0.31 + flecks * 0.09)
		* blend_strength + slope_mask * 0.55, 0.0, 1.0);

	vec3 albedo = mix(col_a, col_b, blend) * mix(0.77, 1.13, macro * 0.68 + detail * 0.32);
	vec3 nrm = mix(nrm_a, nrm_b, blend);
	float rgh = mix(rgh_a, rgh_b, blend) + (flecks - 0.5) * 0.08;

	// Optional reflective damp puddles (showcases Godot 4.7 SSR)
	if (puddle_strength > 0.01) {
		float pmask = smoothstep(0.66 - puddle_strength * 0.18, 0.76 - puddle_strength * 0.12, fbm(world_pos.xz * 0.22 + vec2(4.2, 1.7)));
		pmask *= (1.0 - slope_mask);
		albedo = mix(albedo, albedo * 0.58, pmask * 0.75);
		rgh = mix(rgh, 0.06, pmask);
		nrm = mix(nrm, vec3(0.5, 0.5, 1.0), pmask * 0.85);
		SPECULAR = mix(0.5, 0.92, pmask);
	}

	ALBEDO = albedo;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(rgh, 0.05, 0.96);
	METALLIC = 0.02;
}
