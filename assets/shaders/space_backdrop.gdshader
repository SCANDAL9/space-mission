shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;

uniform vec4 zenith_color : source_color = vec4(0.015, 0.024, 0.048, 1.0);
uniform vec4 band_color : source_color = vec4(0.05, 0.085, 0.16, 1.0);
uniform float band_strength : hint_range(0.0, 1.5) = 0.65;

void fragment() {
	vec3 d = normalize(VERTEX);
	float band = exp(-pow((d.y * 0.8 + d.x * 0.35), 2.0) * 8.0);
	float ripple = 0.8 + 0.2 * sin(d.x * 11.0 + d.z * 7.0);
	ALBEDO = mix(zenith_color.rgb, band_color.rgb, clamp(band * ripple * band_strength, 0.0, 1.0));
}
