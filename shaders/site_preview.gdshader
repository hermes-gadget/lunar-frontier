shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec4 signal_color : source_color = vec4(0.30,0.92,0.84,1.0);
uniform float elevation = 0.0;
uniform float height = 5.0;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	float depth = textureLod(depth_map,SCREEN_UV,0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV,depth)*2.0-1.0;
	#else
	vec3 ndc = vec3(SCREEN_UV*2.0-1.0,depth);
	#endif
	vec4 surface = INV_PROJECTION_MATRIX*vec4(ndc,1.0);
	float hidden = smoothstep(.06,.34,surface.z/max(surface.w,0.00001)-VERTEX.z);
	float y = world.y-elevation;
	float n = clamp(y/height,0.0,1.0);
	float edge = pow(1.0-clamp(dot(normalize(NORMAL),VIEW),0.0,1.0),1.65);
	float alias = clamp(fwidth(y)*8.0,0.0,1.0);
	float grid = (1.0-smoothstep(.02,.12,abs(fract(y*3.0+.5)-.5)))*(1.0-alias);
	float scan = max(0.0,1.0-abs(n-fract(TIME*.24)*1.28+.14)*22.0);
	float shade = dot(normalize(NORMAL),normalize(vec3(-.61,.64,.36)))*.5+.5;
	// Dark fill under lit ribs remains legible against a sunlit rim.
	ALBEDO = signal_color.rgb*(.085+.38*shade+.86*edge+.36*grid+.56*scan);
	float front = clamp(.265+.53*edge+.14*grid+.16*scan,.265,.92);
	float beyond = .021+.18*edge+.17*grid;
	ALPHA = mix(front,beyond,hidden);
}
