shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D stages : source_color, filter_linear, repeat_disable;
uniform sampler2D aim_body : source_color, filter_linear, repeat_disable;
uniform bool independent_arm = false;
uniform float progress : hint_range(0, 1);
void fragment() {
	float stage = progress * 3.0;
	float first = floor(stage);
	vec2 uv = clamp(UV, vec2(0.5 / 256.0), vec2(1.0 - 0.5 / 256.0));
	vec4 a = texture(stages, (uv + vec2(first, 0.0)) / vec2(4.0, 1.0));
	vec4 b = texture(stages, (uv + vec2(min(first + 1.0, 3.0), 0.0)) / vec2(4.0, 1.0));
	float t = smoothstep(0.0, 1.0, fract(stage));
	if (independent_arm) {
		a = texture(aim_body, UV);
		b = a;
	}
	ALPHA = mix(a.a, b.a, t);
	ALBEDO = mix(a.rgb * a.a, b.rgb * b.a, t) / max(ALPHA, 0.0001);
}
