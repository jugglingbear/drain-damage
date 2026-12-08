shader_type spatial;
render_mode blend_mix, cull_disabled;
uniform sampler2D water_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 flow_offset = vec2(0.0);
uniform bool bed_surface = false;
uniform int opening_count = 0;
uniform vec4 openings[32];
uniform bool suit_marker = false;
uniform sampler2D contact_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ripple_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 rider_ground;
uniform float lift_fraction;
uniform bool hovering;
uniform vec2 landing_ground;
uniform float landing_fraction = 1.0;
varying vec3 world_position;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// A pit removes the water surface completely; solid platforms supply their own geometry.
	for (int i = 0; i < opening_count; i++) {
		vec4 rect = openings[i];
		if (world_position.x > rect.x && world_position.x < rect.z &&
			world_position.z > rect.y && world_position.z < rect.w) discard;
	}
	vec2 uv = UV + flow_offset;
	vec2 blend = 1.0 - smoothstep(vec2(0.0), vec2(0.18), min(fract(uv), 1.0-fract(uv)));
	vec4 a = texture(water_texture, uv);
	vec4 b = texture(water_texture, uv+vec2(0.5,0.0));
	vec4 c = texture(water_texture, uv+vec2(0.0,0.5));
	vec4 d = texture(water_texture, uv+vec2(0.5,0.5));
	ALBEDO = mix(mix(a,b,blend.x),mix(c,d,blend.x),blend.y).rgb*vec3(0.32,0.55,0.54);
	if (bed_surface) {
		ALBEDO = texture(water_texture, UV+flow_offset).rgb*vec3(0.45,0.48,0.46);
	}
	ALPHA = bed_surface ? 1.0 : 0.78;
	// These marks share the channel's surface and pit discard above, including
	// partial overlap at a rim. Neither can project onto a wall or pit floor.
	if (suit_marker && !bed_surface) {
		vec2 offset = world_position.xz - rider_ground;
		vec2 contact_uv = offset / (vec2(1.64, 1.19) * mix(1.0, 0.82, lift_fraction)) + vec2(0.5, 0.53);
		float footprint = texture(contact_texture, contact_uv).a;
		float shade = footprint * mix(0.65, 0.60, lift_fraction);
		ALBEDO *= 1.0 - shade;
		ALPHA = mix(ALPHA, 0.89, shade);
		// A small steady wake marks base hover. It vanishes on takeoff.
		if (hovering) {
			vec4 wake = texture(ripple_texture, offset / vec2(1.36, 1.40) + vec2(0.5));
			EMISSION += wake.rgb * wake.a * 1.35;
		} else {
			// Separate the airborne rider's footprint from the smaller food shadows.
			float rim = smoothstep(0.14, 0.29, footprint) * (1.0 - smoothstep(0.36, 0.56, footprint));
			EMISSION += vec3(1.15, 0.53, 0.055) * rim;
		}
		if (landing_fraction < 1.0) {
			vec2 impact = world_position.xz - landing_ground;
			float width = mix(1.1, 3.0, smoothstep(0.0, 1.0, landing_fraction));
			vec4 ring = texture(ripple_texture, impact / width + vec2(0.5));
			EMISSION += ring.rgb * ring.a * 2.8 * (1.0 - smoothstep(0.15, 1.0, landing_fraction));
		}
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
