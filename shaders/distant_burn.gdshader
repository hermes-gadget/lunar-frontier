shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV*2.0-1.0;
	float halo = exp(-dot(p,p)*6.0)*0.25;
	float jet = exp(-length(p*vec2(2.2,1.3))*6.0);
	ALBEDO = vec3(0.54,0.79,1.0)*(halo+jet*6.0);
	ALPHA = clamp(1.0-dot(p,p),0.,1.);
}
