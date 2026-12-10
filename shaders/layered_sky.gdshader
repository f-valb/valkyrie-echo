shader_type sky;

uniform vec4 horizon : source_color = vec4(0.86, 0.72, 0.56, 1.0);
uniform vec4 zenith : source_color = vec4(0.22, 0.46, 0.68, 1.0);
uniform vec4 cloud_color : source_color = vec4(0.96, 0.89, 0.81, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(p.xyx * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
		mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1)), f.x), f.y);
}

void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 gradient = mix(horizon.rgb, zenith.rgb, smoothstep(0.0, 0.78, pow(height, 0.66)));
	vec2 clouds_uv = EYEDIR.xz / (0.26 + height) * vec2(2.7, 5.2);
	float cloud = noise2(clouds_uv) * 0.62 + noise2(clouds_uv * 2.08) * 0.26
		+ noise2(clouds_uv * 4.12) * 0.12;
	float wisps = smoothstep(0.48, 0.83, cloud) * smoothstep(0.015, 0.22, height);
	COLOR = mix(gradient, cloud_color.rgb, wisps * 0.63);
}
