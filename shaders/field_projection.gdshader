shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha, shadows_disabled, fog_disabled;
uniform vec4 signal_color : source_color = vec4(.38, .97, .84, 1.);
varying vec3 local_point;
void vertex() {
	local_point = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	float rim = pow(1.-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),2.5);
	float facing = max(dot(normalize(NORMAL),vec3(.32,.76,.53)),0.);
	float y = local_point.y*6.;
	float stripe = 1.-smoothstep(.015,.055+min(.3,fwidth(y)),abs(fract(y)-.5));
	float wave = 1.-smoothstep(.01,.036,abs(fract(local_point.y*.121-TIME*.26)-.5));
	float opacity = .24+.27*facing+.37*rim+.10*stripe+.12*wave;
	ALBEDO = signal_color.rgb*(.26+.66*facing+.74*rim+.48*wave+.20*stripe);
	ALPHA = clamp(opacity,.2,.98);
}
