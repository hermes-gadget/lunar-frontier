// The expedition owns a single presentation camera. Ignore the root
// lens's trace on reflection captures, the rear camera and downlinks.
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
global uniform vec4 lf_trace_eye;
global uniform vec3 lf_trace_axis;
global uniform sampler2D lf_trace_clear : hint_default_white, filter_nearest, repeat_disable;

float sun_disc(float visibility, mat4 eye, vec2 extent, vec2 uv) {
	if (lf_trace_eye.w>0. && distance(eye[3].xyz,lf_trace_eye.xyz)<1.25
			&& dot(eye[2].xyz,lf_trace_axis)>.985
			&& all(equal(ivec2(extent),textureSize(lf_trace_clear,0)))) {
		// A caster crossing the edge of a cascade may affect both
		// estimates. Never attenuate the same penumbra twice.
		return min(visibility,textureLod(lf_trace_clear,uv,0.).r);
	}
	return visibility;
}
#endif
