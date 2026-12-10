shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.35;
uniform vec4 actor_masks[9];

void fragment() {
	float overlap = 0.0;
	for (int i = 0; i < 9; i++) {
		vec4 mask = actor_masks[i];
		if (mask.z > 0.0 && mask.w > 0.0) {
			float radius = length((SCREEN_UV - mask.xy) / mask.zw);
			overlap = max(overlap, 1.0 - smoothstep(0.65, 1.05, radius));
		}
	}
	ALBEDO = tint.rgb * strength;
	ALPHA = tint.a * mix(1.0, 0.12, overlap);
}
