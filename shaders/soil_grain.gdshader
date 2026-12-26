shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, specular_disabled, depth_draw_never;

// Basis lengths pack radius, landing time and mineral tone independently.
// Birth epochs are kept short even in an hours-long session on a half-float GPU.
uniform float epoch_seconds = 0.;
varying float tone;
varying float visibility;

void vertex() {
	float t = epoch_seconds - INSTANCE_CUSTOM.w;
	float duration = length(MODEL_MATRIX[1].xyz);
	visibility = 0.;
	tone = length(MODEL_MATRIX[2].xyz);
	NORMAL = mat3(VIEW_MATRIX) * normalize(vec3(.43 - tone, .82, tone * .7 - .26));
	if (t < 0. || t >= duration) {
		VERTEX = vec3(0.,0.,-1.);
	} else {
		vec3 v = INSTANCE_CUSTOM.xyz;
		vec3 position = MODEL_MATRIX[3].xyz + v*t - vec3(0.,.81*t*t,0.);
		vec2 projected = (mat3(VIEW_MATRIX)*(v - vec3(0.,1.62*t,0.))).xy;
		float radius = length(MODEL_MATRIX[0].xyz);
		vec2 along = normalize(projected+vec2(.00001));
		vec2 side = vec2(-along.y,along.x);
		vec2 edge = UV*2.-1.;
		vec2 exposure = along * edge.y*(radius+.0026*length(projected))
						+ side * edge.x*radius;
		VERTEX = (VIEW_MATRIX*vec4(position,1.)).xyz + vec3(exposure,0.);
		visibility = smoothstep(0., .027, min(t+.008,duration-t));
	}
}

void fragment() {
	vec2 a = UV*2.-1.;
	vec3 dust = mix(vec3(.097,.092,.091),vec3(.50,.488,.472),tone);
	ALBEDO = dust;
	ROUGHNESS = .88;
	ALPHA = visibility * (.76+.16*tone) * (1.-smoothstep(.21,1.,dot(a,a)));
}
