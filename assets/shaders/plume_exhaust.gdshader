shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 core_color : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.35, 0.76, 1.0, 0.85);
uniform vec4 tail_color : source_color = vec4(1.0, 0.48, 0.14, 0.0);
uniform float intensity : hint_range(0.0, 3.0) = 1.4;

void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);
	float radial = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	float mach = 0.75 + 0.25 * sin(along * 26.0 - TIME * 42.0);
	float fade = pow(1.0 - along, 1.35) * radial;
	vec3 col = mix(core_color.rgb, mid_color.rgb, smoothstep(0.05, 0.45, along));
	col = mix(col, tail_color.rgb, smoothstep(0.5, 0.98, along));
	ALBEDO = col * mach * intensity * fade * 2.0;
	ALPHA = clamp(fade * intensity, 0.0, 1.0);
}
