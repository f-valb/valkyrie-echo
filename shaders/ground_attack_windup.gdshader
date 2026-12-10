shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec4 warning_color : source_color;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float distance_from_center = length(UV * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.98, 1.0, distance_from_center);
	float rim = smoothstep(0.93, 0.96, distance_from_center);
	float fill = 1.0 - smoothstep(progress - 0.02, progress, distance_from_center);
	ALBEDO = mix(warning_color.rgb, vec3(1.0), rim * 0.55);
	ALPHA = edge * max(rim, 0.22 + fill * 0.40);
}
