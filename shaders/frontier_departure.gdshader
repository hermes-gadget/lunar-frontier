shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// A distant thrust plume, viewed from the settlement. Keep a narrow white
// core and a faint widening blue exhaust even without post-process bloom.
void fragment() {
	vec2 p = (UV - vec2(0.75, 0.5)) * vec2(2.617, 1.0);
	float r2 = dot(p, p);
	float core = 5.4 * exp(-r2 * 310.0);
	float halo = 0.52 * exp(-r2 * 18.0);
	float aft = max(0.0, -p.x);
	float width = 0.049 + aft * 0.106;
	float jet = (1.0 - smoothstep(-0.21, 0.0, p.x)) * exp(-aft * 2.65);
	jet *= exp(-p.y * p.y / (width * width));
	ALBEDO = vec3(0.92, 0.98, 1.0) * core
		+ vec3(0.29, 0.62, 1.0) * (halo + jet * 1.6);
	// Leave no hard edge on the black sky at the back of the jet.
	ALPHA = smoothstep(0.0, 0.22, UV.x) * (1.0 - smoothstep(0.4, 0.5, abs(UV.y - 0.5)));
}
