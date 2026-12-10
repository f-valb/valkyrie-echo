shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec4 warning_color : source_color;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float surface_bias = 0.05;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * view_pos;

	// Clear raised ground without shifting the click-plane footprint.
	vec3 view_ray = PROJECTION_MATRIX[3][3] == 0.0 ? view_pos.xyz : vec3(0.0, 0.0, -1.0);
	float ray_y = (INV_VIEW_MATRIX * vec4(view_ray, 0.0)).y;
	if (ray_y < -0.001) {
		vec4 raised_pos = PROJECTION_MATRIX * vec4(view_pos.xyz + view_ray * (surface_bias / ray_y), 1.0);
		if (raised_pos.w > 0.0) {
			POSITION.z = raised_pos.z * POSITION.w / raised_pos.w;
		}
	}
}

void fragment() {
	float distance_from_center = length(UV * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.98, 1.0, distance_from_center);
	float rim = smoothstep(0.93, 0.96, distance_from_center);
	float fill = 1.0 - smoothstep(progress - 0.02, progress, distance_from_center);
	ALBEDO = mix(warning_color.rgb, vec3(1.0), rim * 0.55);
	ALPHA = edge * max(rim, 0.22 + fill * 0.40);
}
