shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec4 warning_color : source_color;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float surface_bias = 0.05;

void fragment() {
	// Bias depth after clipping so the rim stays on the click plane.
	vec3 view_ray = PROJECTION_MATRIX[3][3] == 0.0 ? VERTEX : vec3(0.0, 0.0, -1.0);
	float ray_y = (INV_VIEW_MATRIX * vec4(view_ray, 0.0)).y;
	DEPTH = FRAGCOORD.z;
	if (ray_y < -0.001) {
		vec4 raised_pos = PROJECTION_MATRIX * vec4(VERTEX + view_ray * (surface_bias / ray_y), 1.0);
		if (raised_pos.w > 0.0) {
			float raised_depth = raised_pos.z / raised_pos.w;
			DEPTH = clamp((raised_depth - CLIP_SPACE_FAR) / (1.0 - CLIP_SPACE_FAR), 0.0, 1.0);
		}
	}

	float distance_from_center = length(UV * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.98, 1.0, distance_from_center);
	float rim = smoothstep(0.93, 0.96, distance_from_center);
	float fill = 1.0 - smoothstep(progress - 0.02, progress, distance_from_center);
	ALBEDO = mix(warning_color.rgb, vec3(1.0), rim * 0.55);
	ALPHA = edge * max(rim, 0.22 + fill * 0.40);
}
