shader_type spatial;

uniform vec4 low_color : source_color = vec4(0.24, 0.25, 0.28, 1.0);
uniform vec4 high_color : source_color = vec4(0.45, 0.46, 0.50, 1.0);
uniform float roughness_base : hint_range(0.2, 1.0) = 0.88;
uniform float detail_scale : hint_range(0.05, 2.0) = 0.35;
uniform float use_terminator : hint_range(0.0, 1.0) = 0.0;
uniform float terminator_x = 0.0;
uniform float terminator_softness : hint_range(0.2, 10.0) = 2.6;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying float v_height;
varying vec3 v_world_pos;

void vertex() {
	v_height = VERTEX.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = v_world_pos.xz * detail_scale * 0.25;
	vec2 uv_b = v_world_pos.xz * detail_scale * 1.15;
	float n1 = texture(noise_tex, uv_a).r;
	float n2 = texture(noise_tex, uv_b).r;
	float slope = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
	float blend = clamp(n1 * 0.65 + n2 * 0.35 + v_height * 0.14 - slope * 0.2, 0.0, 1.0);
	vec3 base_col = mix(low_color.rgb, high_color.rgb, blend);
	if (use_terminator > 0.5) {
		float shadow_mask = smoothstep(terminator_x - terminator_softness, terminator_x + terminator_softness, v_world_pos.x + (n1 - 0.5) * 1.4);
		vec3 night_col = base_col * vec3(0.16, 0.22, 0.36);
		base_col = mix(base_col * 1.12, night_col, shadow_mask);
	}
	ALBEDO = base_col;
	ROUGHNESS = clamp(roughness_base + (n2 - 0.5) * 0.12, 0.35, 0.98);
	METALLIC = 0.04;
	SPECULAR = 0.18;
}
