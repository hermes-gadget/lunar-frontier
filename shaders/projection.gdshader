shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 signal_color : source_color = vec4(0.30,0.92,0.84,1.0);
uniform bool deployment = false;
uniform bool guide = false;
uniform float elevation = 0.0;
uniform float height = 5.0;
uniform float progress : hint_range(0.0,1.0) = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	float y = world.y - elevation;
	float n = clamp(y / height,0.0,1.0);
	float edge = pow(1.0-clamp(dot(normalize(NORMAL),VIEW),0.0,1.0),2.3);
	float band = abs(fract(y*4.0+0.5)-0.5);
	float survey = 1.0 - smoothstep(0.015,0.05+min(0.2,fwidth(y)),band);
	float x = deployment ? progress*1.22-.09 : fract(TIME*.27)*1.20-.1;
	float scan = max(0.0,1.0-abs(n-x)*17.0);
	vec3 glow = signal_color.rgb*(.49+edge*.84+survey*.22+scan*.74);
	ALBEDO = mix(glow,vec3(1.),pow(scan,3.)*.64);
	if (guide) {
		ALBEDO = signal_color.rgb;
		ALPHA = 0.92;
	} else if (deployment) {
		ALPHA = max(scan*.95,smoothstep(x-.05,x,n)*(.22+.31*edge+.12*survey));
	} else {
		ALPHA = clamp(.27+.33*edge+.08*survey+.15*scan,.28,.78);
	}
}
