shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never;

uniform vec4 corona_inner : source_color = vec4(1.0, 0.78, 0.34, 0.88);
uniform vec4 corona_outer : source_color = vec4(1.0, 0.30, 0.05, 0.0);
uniform float power_falloff : hint_range(1.2, 6.0) = 2.2;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.1;

void fragment() {
	float mu = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float angle = atan(NORMAL.y, NORMAL.x);
	float streamer = 0.84 + 0.16 * sin(angle * 8.0 + TIME * pulse_speed) * cos(NORMAL.z * 6.0 - TIME * 0.7);
	float falloff = pow(mu, power_falloff) * streamer;
	vec3 col = mix(corona_outer.rgb, corona_inner.rgb, clamp(mu * 1.15, 0.0, 1.0));
	ALBEDO = col * falloff * 1.45;
	ALPHA = clamp(falloff * corona_inner.a, 0.0, 1.0);
}
