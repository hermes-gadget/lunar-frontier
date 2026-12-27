shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, specular_disabled, depth_draw_never;

// Same bounded launch packets as soil_grain. Resolve subpixel ejecta on
// the chase camera, with a short exposure along their relative motion.
uniform float epoch_seconds;
uniform vec3 observer_velocity = vec3(0.);
varying float tone;
varying float coverage;

void vertex() {
	float t = epoch_seconds-INSTANCE_CUSTOM.w;
	float duration = length(MODEL_MATRIX[1].xyz);
	coverage = 0.;
	tone = length(MODEL_MATRIX[2].xyz);
	vec3 n = vec3(cos(31.*tone),1.55,sin(31.*tone));
	NORMAL = mat3(VIEW_MATRIX)*normalize(n);
	if (t<0. || t>=duration) {
		VERTEX = vec3(0.,0.,-1.);
	} else {
		vec3 v = INSTANCE_CUSTOM.xyz;
		vec3 p = MODEL_MATRIX[3].xyz+v*t-vec3(0.,.81*t*t,0.);
		vec3 center = (VIEW_MATRIX*vec4(p,1.)).xyz;
		float depth = max(.01,-center.z);
		float pixel = 2.*depth/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
		vec3 motion = mat3(VIEW_MATRIX)*(v-observer_velocity-vec3(0.,1.62*t,0.));
		vec2 flow = motion.xy+center.xy*motion.z/depth;
		vec2 along = normalize(flow+vec2(.00001));
		vec2 side = vec2(-along.y,along.x);
		float size = length(MODEL_MATRIX[0].xyz);
		float radius = max(size,min(.016,pixel*.93));
		float exposure = min(radius*1.65,.0024*length(flow));
		vec2 edge = UV*2.-1.;
		vec2 offset = along*edge.y*(radius+exposure)+side*edge.x*radius;
		VERTEX = center+vec3(offset,0.);
		// Cap angular size without making distant grains into bright dots.
		coverage = clamp(1.55*size/pixel,.32,1.)*(1.-smoothstep(20.,32.,depth));
		coverage *= smoothstep(0.,.024,min(t+.007,duration-t));
	}
}

void fragment() {
	vec2 edge = UV*2.-1.;
	vec3 dust = mix(vec3(.105,.103,.101),vec3(.52,.506,.49),tone);
	ALBEDO = OUTPUT_IS_SRGB ? pow(dust,vec3(.454545)) : dust;
	ROUGHNESS = .95;
	ALPHA = coverage*(.73+.16*tone)*(1.-smoothstep(.18,1.,dot(edge,edge)));
}
