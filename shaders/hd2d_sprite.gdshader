shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform vec2 grid_size = vec2(4.0, 8.0);
uniform vec2 frame_coord = vec2(0.0, 0.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.45;
uniform vec3 rim_color : source_color = vec3(1.0, 0.94, 0.82);

void vertex() {
	// Y-axis cylindrical billboard facing camera (classic RO 2.5D upright sprite)
	vec3 cam_right = vec3(VIEW_MATRIX[0][0], 0.0, VIEW_MATRIX[2][0]);
	cam_right = normalize(cam_right);
	vec3 world_up = vec3(0.0, 1.0, 0.0);
	vec3 cam_forward = normalize(cross(world_up, cam_right));
	mat4 billboard = mat4(
		vec4(cam_right * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(world_up * length(MODEL_MATRIX[1].xyz), 0.0),
		vec4(cam_forward * length(MODEL_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
}

void fragment() {
	vec2 cell_uv = (UV + frame_coord) / grid_size;
	vec4 tex = texture(albedo_tex, cell_uv);
	if (tex.a < 0.45) {
		discard;
	}
	vec3 col = tex.rgb * tint_color.rgb;
	ALBEDO = mix(col, vec3(1.0, 0.96, 0.92), hit_flash);
	NORMAL_MAP = texture(normal_tex, cell_uv).rgb;
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = 0.58;
	SPECULAR = 0.35;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	EMISSION = rim_color * fresnel * rim_strength + vec3(1.0, 0.85, 0.7) * hit_flash * 1.4;
}
