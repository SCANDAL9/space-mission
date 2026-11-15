shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never;

uniform vec4 corona_inner : source_color = vec4(1.0, 0.72, 0.28, 0.85);
uniform vec4 corona_outer : source_color = vec4(1.0, 0.35, 0.08, 0.0);
uniform float power_falloff : hint_range(1.2, 6.0) = 2.6;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.1;

void fragment() {
	float ndv = clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float angle = atan(NORMAL.y, NORMAL.x);
	float streamer = 0.88 + 0.12 * sin(angle * 7.0 + TIME * pulse_speed) * cos(NORMAL.z * 5.0 - TIME * 0.7);
	float rim = pow(ndv, power_falloff) * streamer;
	vec3 col = mix(corona_outer.rgb, corona_inner.rgb, rim);
	ALBEDO = col * rim * 1.65;
	ALPHA = clamp(rim * corona_inner.a, 0.0, 1.0);
}
