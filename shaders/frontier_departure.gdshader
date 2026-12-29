shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// A distant thrust plume, viewed from the settlement. Keep a narrow white
// core and a faint widening blue exhaust even without post-process bloom.
void fragment() {
	vec2 p = (UV - vec2(0.75, 0.5)) * vec2(2.617, 1.0);
	float r2 = dot(p, p);
	// Preserve the point's integrated energy when its core subtends
	// less than one pixel during throttle-up or at low render scales.
	vec2 px = fwidth(p);
	float blur2 = min(.1,dot(px,px)*.08333);
	float radius2 = 1./310. + blur2;
	float core = 5.4 * exp(-r2/radius2) / (310.*radius2);
	float halo = 0.52 * exp(-r2 * 18.0);
	float aft = max(0.0, -p.x);
	float width = 0.049 + aft * 0.106;
	float jet = (1.0 - smoothstep(-.08, .0, p.x)) * exp(-aft * 2.65);
	float footprint = width*width + blur2;
	jet *= exp(-p.y*p.y/footprint) * width / sqrt(footprint);
	ALBEDO = vec3(0.92, 0.98, 1.0) * core
		+ vec3(0.29, 0.62, 1.0) * (halo + jet * 1.6);
	// Leave no hard edge on the black sky at the back of the jet.
	ALPHA = smoothstep(0.0, 0.22, UV.x) * (1.0 - smoothstep(0.4, 0.5, abs(UV.y - 0.5)));
}
