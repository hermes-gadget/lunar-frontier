shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_disabled;

// Two short columns confined to the pressure vessel, lit only by the
// existing room lights. Integrate from the front of the box to its exit.
uniform vec2 charge;
varying vec3 at;
varying flat vec3 eye;

void vertex() {
	at = VERTEX;
	mat4 model_eye = inverse(MODELVIEW_MATRIX);
	eye = model_eye[3].xyz;
}

void fragment() {
	vec3 ray = normalize(at-eye);
	vec3 extent = vec3(.59,.44,1.25);
	vec3 spans = (extent-sign(ray)*at)/max(abs(ray),vec3(.0001));
	float length_m = max(0.,min(spans.x,min(spans.y,spans.z)));
	float amount = 0.;
	float stage = charge.x;
	float pulse = smoothstep(.065,.24,stage)*(1.-smoothstep(.72,.997,stage))*charge.y;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	const int STEPS = 7;
#else
	const int STEPS = 4;
#endif
	for (int i=0;i<STEPS;i++) {
		vec3 p = at+ray*(length_m*(float(i)+.5)/float(STEPS));
		float h = .44-p.y;
		float phase = 17.*h-16.*stage+p.z*3.6;
		vec2 section = vec2(p.x,abs(p.z)-.6965)+.071*h*vec2(sin(phase),cos(phase+6.*p.x));
		section /= vec2(.22,.24)+.33*h;
		float core = max(0.,1.-dot(section,section));
		float wake = .82+.18*sin(phase+11.*p.x);
		amount += core*core*wake*(1.-smoothstep(.05,.87,h));
	}
	ALBEDO = vec3(.82,.92,.99);
	ALPHA = min(.19,.85*pulse*length_m*amount/float(STEPS));
}

void light() {
	// Broad scattering lobe towards the two diffusers. Never emissive.
	float forward = max(0.,-dot(LIGHT,VIEW));
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.65+.52*forward*forward)/PI;
}
