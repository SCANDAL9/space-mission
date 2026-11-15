shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never;

uniform vec4 atmosphere_color : source_color = vec4(0.32, 0.65, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float intensity : hint_range(0.0, 4.0) = 1.15;

void fragment() {
	float fresnel = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), rim_power);
	ALBEDO = atmosphere_color.rgb * fresnel * intensity;
	ALPHA = clamp(fresnel * atmosphere_color.a, 0.0, 1.0);
}
