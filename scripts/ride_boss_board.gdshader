shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D rider_texture : source_color, filter_linear, repeat_disable;
uniform sampler2D board_regions : filter_nearest, repeat_disable;
// Map incoming sprite UV to the same contact-registered 256px cell as the armor.
uniform vec4 cell_rect;
uniform vec2 mask_cell;
uniform float progress;
uniform sampler2D hood_trim : filter_nearest, repeat_disable;
uniform float hood_coverage;
uniform sampler2D arm_mask : filter_nearest, repeat_disable;
uniform bool independent_arm = false;
void fragment() {
	vec4 rider = texture(rider_texture, UV);
	vec2 cell = cell_rect.xy + UV * cell_rect.zw;
	vec2 mask_uv = (mask_cell + clamp(cell, vec2(0.001), vec2(0.999))) / vec2(3.0, 2.0);
	float board = texture(board_regions, mask_uv).r;
	// Pull the original rounded ends inward, so the receding board retains its silhouette.
	if (board > 0.5 && progress > 0.0) {
		vec2 source_cell = cell;
		source_cell.x = 0.5 + (cell.x - 0.5) / max(1.0 - progress, 0.001);
		vec2 original_uv = (source_cell - cell_rect.xy) / cell_rect.zw;
		vec2 source_mask_uv = (mask_cell + clamp(source_cell, vec2(0.001), vec2(0.999))) / vec2(3.0, 2.0);
		rider = texture(rider_texture, original_uv);
		rider.a *= texture(board_regions, source_mask_uv).r * (1.0 - smoothstep(0.80, 1.0, progress));
		if (source_cell.x < 0.0 || source_cell.x > 1.0) { rider.a = 0.0; }
	}
	if (hood_coverage > 0.0) {
		rider.a *= 1.0 - hood_coverage * texture(hood_trim, cell).r;
	}
	if (independent_arm) { rider.a *= 1.0-texture(arm_mask,cell).r; }
	ALBEDO = rider.rgb;
	ALPHA = rider.a;
	ALPHA_SCISSOR_THRESHOLD = 0.3;
}
